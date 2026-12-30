defmodule KuToDoWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :kutodo

  alias KuToDo.{Accounts, ProfilePictures}

  plug Plug.Static,
    at: "/",
    from: :kutodo,
    only: ~w(
      app.css fonts profile.js import.js storage.js task-card.js worker.js
      licenses
      favicon.ico favicon.svg kutodo-horizontal-light.svg kutodo-horizontal-dark.svg
      manifest.webmanifest apple-touch-icon.png icon-192.png icon-512.png icon-maskable-512.png
    )

  if code_reloading? do
    plug Phoenix.CodeReloader
  end

  plug Plug.RequestId
  plug Plug.Head
  plug :no_store
  plug KuToDoWeb.MobileAPI
  plug Plug.Parsers, parsers: [:urlencoded, :multipart, :json], json_decoder: Jason

  @secure_cookie Application.compile_env(:kutodo, :secure_cookie, false)
  plug Plug.Session,
    store: :cookie,
    key: "_kutodo",
    signing_salt: "kutodo-session",
    max_age: Accounts.session_lifetime(),
    http_only: true,
    secure: @secure_cookie,
    same_site: "Lax"

  plug :sync
  plug :profile_picture
  plug Hologram.Router
  plug :not_found

  # Only same-origin script can set the custom header. No CORS preflight is served.
  defp sync(%{method: "POST", path_info: ["sync"]} = conn, _opts) do
    conn = fetch_session(conn)
    id = Hologram.Runtime.Session.get_user_id(conn)

    with ["1"] <- get_req_header(conn, "x-kutodo-sync"),
         ["application/json" <> _] <- get_req_header(conn, "content-type"),
         %{"username" => name, "list" => list, "operations" => ops}
         when is_integer(list) and list > 0 and list <= 9_007_199_254_740_991 and is_list(ops) and
                length(ops) <= 50 <- conn.body_params,
         true <- Enum.all?(ops, &is_map/1),
         %{username: ^name} <- Accounts.current_user(id, get_session(conn, :token)) do
      errors = KuToDo.Sync.push(id, list, ops)
      board = KuToDoWeb.TasksPage.load_board(id, list)

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(%{board: board, errors: errors}))
      |> halt()
    else
      user when is_nil(user) or is_map(user) -> conn |> send_resp(401, "Sign in again") |> halt()
      _ -> conn |> send_resp(400, "Invalid sync request") |> halt()
    end
  end

  defp sync(conn, _opts), do: conn

  defp profile_picture(%{method: "GET", path_info: ["pictures", key]} = conn, opts) do
    conn = fetch_session(conn)
    id = Hologram.Runtime.Session.get_user_id(conn)

    with %{id: viewer} <- Accounts.current_user(id, get_session(conn, :token)),
         png when is_binary(png) <- ProfilePictures.fetch(viewer, key) do
      conn
      |> put_resp_header("x-content-type-options", "nosniff")
      |> put_resp_content_type("image/png", nil)
      |> send_resp(200, png)
      |> halt()
    else
      _ -> conn |> not_found(opts) |> halt()
    end
  end

  defp profile_picture(conn, _opts), do: conn

  defp no_store(conn, _opts) do
    conn
    |> put_resp_header("cache-control", "no-store")
    |> put_resp_header("referrer-policy", "no-referrer")
    |> put_resp_header("x-content-type-options", "nosniff")
  end

  defp not_found(conn, _opts), do: send_resp(conn, 404, "Not found")
end
