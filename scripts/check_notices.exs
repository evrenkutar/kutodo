# HOLOGRAM_START=1 mix run scripts/check_notices.exs
alias KuToDoWeb.Endpoint

get = fn path ->
  conn = Plug.Test.conn(:get, path) |> Endpoint.call(Endpoint.init([]))
  unless conn.status == 200, do: raise("#{path}: HTTP #{conn.status}")
  conn.resp_body
end

login = get.("/")

for path <- ["/privacy", "/terms", "/fonts/Nunito-OFL.txt", "/licenses/dependencies.txt"] do
  unless login =~ ~s(href="#{path}"), do: raise("Missing link: #{path}")
  body = get.(path)
  if body == "" or body =~ ~s(class="auth"), do: raise("Not public: #{path}")
  IO.puts("OK #{path}")
end
