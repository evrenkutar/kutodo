defmodule KuToDoWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :kutodo

  plug Plug.Static, at: "/", from: :kutodo, only: ~w(app.css favicon.svg)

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
    same_site: "Lax"

  plug Hologram.Router
  plug :not_found

  defp no_store(conn, _opts), do: put_resp_header(conn, "cache-control", "no-store")
  defp not_found(conn, _opts), do: send_resp(conn, 404, "Not found")
end
