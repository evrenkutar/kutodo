import Config

port = String.to_integer(System.get_env("PORT", "4000"))
{:ok, ip} = :inet.parse_address(String.to_charlist(System.get_env("BIND_ADDRESS", "127.0.0.1")))

# Hologram reads the signing key directly from the environment in a release.
if System.get_env("SECRET_KEY_BASE") in [nil, ""] do
  System.put_env("SECRET_KEY_BASE", Base.encode64(:crypto.strong_rand_bytes(64)))
end

if config_env() == :prod do
  config :kutodo, KuToDoWeb.Endpoint, server: true
end

config :kutodo, KuToDoWeb.Endpoint,
  http: [ip: ip, port: port],
  secret_key_base: System.fetch_env!("SECRET_KEY_BASE")

if config_env() == :test do
  File.mkdir_p!(Path.expand("../tmp", __DIR__))
else
  database = Path.expand(System.get_env("DATABASE_PATH", "data/kutodo.db"))
  File.mkdir_p!(Path.dirname(database))
  config :kutodo, KuToDo.Repo, database: database
end
