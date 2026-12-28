defmodule KuToDoWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :kutodo

  alias KuToDo.{Accounts, ProfilePictures}

  plug Plug.Static,
    at: "/",
    from: :kutodo,
    only: ~w(
      app.css favicon.svg profile.js import.js
      manifest.webmanifest apple-touch-icon.png icon-192.png icon-512.png
    )

  if code_reloading? do
    plug Phoenix.CodeReloader
  end

  plug Plug.RequestId
  plug Plug.Head
  plug Plug.Parsers, parsers: [:urlencoded, :multipart, :json], json_decoder: Jason
  plug :no_store

  plug Plug.Session,
    store: :cookie,
    key: "_kutodo",
    signing_salt: "kutodo-session",
    max_age: Accounts.session_lifetime(),
    same_site: "Lax"

  plug :profile_picture
  plug Hologram.Router
  plug :not_found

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
  defp no_store(conn, _opts), do: put_resp_header(conn, "cache-control", "no-store")
  defp not_found(conn, _opts), do: send_resp(conn, 404, "Not found")
end
