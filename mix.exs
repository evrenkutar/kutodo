defmodule KuToDo.MixProject do
  use Mix.Project

  def project do
    [
      app: :kutodo,
      version: "0.1.0",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      compilers: Mix.compilers() ++ [:hologram],
      listeners: [Phoenix.CodeReloader],
      aliases: ["assets.deploy": ["tailwind kutodo --minify"]],
      deps: deps()
    ]
  end

  def application do
    [mod: {KuToDo.Application, []}, extra_applications: [:logger, :crypto]]
  end

  defp deps do
    [
      {:phoenix, "~> 1.8.0"},
      {:phoenix_html, "~> 4.1"},
      {:bandit, "~> 1.7"},
      {:hologram, "~> 0.13.5"},
      {:ecto_sqlite3, "~> 0.22"},
      {:ecto_sql, "~> 3.13"},
      {:argon2_elixir, "~> 5.0"},
      {:tailwind, "~> 0.5.2", runtime: Mix.env() == :dev},
      {:jason, "~> 1.4"}
    ]
  end
end
