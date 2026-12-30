import Config

config :kutodo, KuToDoWeb.Endpoint,
  adapter: Bandit.PhoenixAdapter,
  url: [host: "localhost"],
  render_errors: [formats: [html: KuToDoWeb.ErrorHTML], layout: false],
  pubsub_server: KuToDo.PubSub,
  code_reloader: config_env() == :dev

config :phoenix, :json_library, Jason

config :kutodo, :secure_cookie, config_env() == :prod

config :phoenix,
       :filter_parameters,
       ~w(password token authorization cookie note title pixels export_data operations)

config :kutodo, ecto_repos: [KuToDo.Repo]
config :kutodo, KuToDo.Repo, pool_size: 4, log: false

config :tailwind,
  version: "4.3.0",
  kutodo: [
    args: ~w(--input=assets/css/app.css --output=priv/static/app.css),
    cd: Path.expand("..", __DIR__)
  ]

if config_env() == :dev do
  config :kutodo, KuToDoWeb.Endpoint,
    watchers: [tailwind: {Tailwind, :install_and_run, [:kutodo, ~w(--watch)]}]
end

if config_env() == :test do
  config :kutodo, KuToDo.Repo,
    database: Path.expand("../tmp/test.db", __DIR__),
    pool: Ecto.Adapters.SQL.Sandbox

  config :argon2_elixir, t_cost: 1, m_cost: 8
  config :logger, level: :warning
end
