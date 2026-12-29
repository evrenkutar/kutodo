defmodule KuToDoWeb.MobileAPI do
  @moduledoc "Versioned JSON interface for native clients. Independent of browser cookies and page state."
  @behaviour Plug
  import Plug.Conn
  alias KuToDo.{Accounts, ProfilePictures, Sync, Tasks}

  @impl true
  def init(opts), do: opts

  @impl true
  def call(%{path_info: ["api", "v1" | path]} = conn, _) do
    {status, result} = request(conn, conn.method, path)
    conn = if status == 401, do: put_resp_header(conn, "www-authenticate", "Bearer"), else: conn

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status, Jason.encode!(result))
    |> halt()
  end

  def call(conn, _), do: conn

  defp request(conn, "POST", ["session"]) do
    with {:ok, body} <- json(conn),
         %{"username" => name, "password" => password}
         when is_binary(name) and is_binary(password) <- body do
      case Accounts.sign_in(name, password) do
        {:ok, id} ->
          token = Accounts.start_session(id)
          user = Accounts.current_user(id, token)
          {201, %{token: "#{id}.#{token}", user: user}}

        {:error, _} ->
          {401, %{error: "invalid_credentials"}}
      end
    else
      {status, _} = error when is_integer(status) -> error
      _ -> invalid()
    end
  end

  defp request(conn, method, path) do
    with ["Bearer " <> bearer] <- get_req_header(conn, "authorization"),
         {id, "." <> token} when byte_size(token) == 43 <- identifier(bearer),
         %{} = user <- Accounts.current_user(id, token) do
      case {method, path} do
        {"GET", ["session"]} ->
          {200, %{user: user}}

        {"DELETE", ["session"]} ->
          Accounts.sign_out(token)
          {200, %{ok: true}}

        {"PUT", ["profile", "picture"]} ->
          with {:ok, body} <- json(conn), do: save_picture(id, body)

        {"DELETE", ["profile", "picture"]} ->
          {:ok, key} = ProfilePictures.remove(id)
          {200, %{picture: key}}

        {"GET", ["pictures", key]} ->
          case ProfilePictures.fetch(id, key) do
            nil -> missing()
            png -> {200, %{png: Base.encode64(png)}}
          end

        {"GET", ["lists"]} ->
          {200, %{lists: Tasks.visible_lists(id), icons: Enum.map(Tasks.icons(), &elem(&1, 0))}}

        {"POST", ["lists"]} ->
          with {:ok, body} <- json(conn), do: create(id, body)

        {_, ["lists", raw | rest]} ->
          case identifier(raw) do
            {list, ""} -> list_request(conn, method, rest, id, list)
            _ -> missing()
          end

        _ ->
          missing()
      end
    else
      _ -> {401, %{error: "unauthorized"}}
    end
  end

  defp identifier(raw) when byte_size(raw) <= 64 do
    case Integer.parse(raw) do
      {id, _} = parsed when id in 1..9_007_199_254_740_991 -> parsed
      _ -> nil
    end
  end

  defp identifier(_), do: nil

  defp save_picture(id, %{"rgba" => data}) do
    case ProfilePictures.save(id, data) do
      {:ok, key} -> {200, %{picture: key}}
      {:error, _} -> {422, %{error: "invalid_picture"}}
    end
  end

  defp save_picture(_, _), do: invalid()

  defp create(user, %{"name" => name}) when is_binary(name) do
    case Tasks.create_list(user, name) do
      {:ok, id} -> {201, %{id: id}}
      {:error, message} -> {422, %{error: "invalid_list", message: message}}
    end
  end

  defp create(_, _), do: invalid()

  defp list_request(_, "GET", [], user, list), do: snapshot(user, list, [])

  defp list_request(conn, "POST", ["sync"], user, list) do
    with {:ok, body} <- json(conn), do: sync(user, list, body)
  end

  defp list_request(conn, "POST", ["actions"], user, list) do
    with {:ok, body} <- json(conn), do: edit(user, list, action(body))
  end

  defp list_request(_, "DELETE", [], user, list), do: edit(user, list, :remove_list)
  defp list_request(_, _, _, _, _), do: missing()

  defp action(%{"kind" => "rename", "value" => name}) when is_binary(name), do: {:rename, name}
  defp action(%{"kind" => "icon", "value" => icon}) when is_binary(icon), do: {:icon, icon}
  defp action(%{"kind" => "share", "value" => name}) when is_binary(name), do: {:share, name}
  defp action(%{"kind" => "revoke", "value" => name}) when is_binary(name), do: {:revoke, name}
  defp action(%{"kind" => "toggle_star"}), do: :star_list
  defp action(%{"kind" => "clear_completed"}), do: :clear_completed
  defp action(_), do: nil

  defp edit(_, _, nil), do: invalid()

  defp edit(user, list, change) do
    case Tasks.edit(user, list, change) do
      {:ok, _} -> {200, %{ok: true}}
      {:error, "List unavailable."} -> missing()
      {:error, message} -> {422, %{error: "invalid_action", message: message}}
    end
  end

  defp sync(user, list, %{"operations" => ops}) when is_list(ops) and length(ops) <= 50 do
    if Enum.all?(ops, &operation?/1) and Enum.uniq_by(ops, & &1["key"]) == ops do
      snapshot(user, list, Sync.push(user, list, ops))
    else
      invalid()
    end
  end

  defp sync(_, _, _), do: invalid()

  defp operation?(%{"key" => key, "kind" => kind}) when is_binary(key) and is_binary(kind),
    do: byte_size(key) == 36 and match?({:ok, _}, Ecto.UUID.cast(key))

  defp operation?(_), do: false

  # The web workspace falls back to the first visible list. An API URL must match exactly.
  defp snapshot(user, list, errors) do
    case Tasks.workspace(user, list, :sync) do
      %{active: %{id: ^list} = active, members: members, pictures: pictures, tasks: tasks} ->
        {200, %{list: active, members: members, pictures: pictures, tasks: tasks, errors: errors}}

      _ ->
        missing()
    end
  end

  defp json(conn) do
    with [type] <- get_req_header(conn, "content-type"),
         {:ok, "application", "json", _} <- Plug.Conn.Utils.media_type(type) do
      case read_body(conn, length: 1_000_000) do
        {:more, _, _} ->
          {413, %{error: "body_too_large"}}

        {:ok, data, _} ->
          case Jason.decode(data) do
            {:ok, body} when is_map(body) -> {:ok, body}
            _ -> invalid()
          end

        _ ->
          invalid()
      end
    else
      _ -> {415, %{error: "json_required"}}
    end
  end

  defp invalid, do: {400, %{error: "invalid_request"}}
  defp missing, do: {404, %{error: "not_found"}}
end
