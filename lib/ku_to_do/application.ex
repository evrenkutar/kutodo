defmodule KuToDo.Application do
  use Application

  @impl true
  def start(_type, _args) do
    # Initialize WAL once before the pool opens concurrent connections to a new file.
    opts = Keyword.put(KuToDo.Repo.config(), :journal_mode, :wal)

    case Ecto.Adapters.SQLite3.storage_up(opts) do
      :ok -> :ok
      {:error, :already_up} -> :ok
    end

    children = [
      {Phoenix.PubSub, name: KuToDo.PubSub},
      KuToDo.Repo,
      {Ecto.Migrator, repos: [KuToDo.Repo]},
      KuToDo.LoginLimit,
      KuToDoWeb.Endpoint
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: KuToDo.Supervisor)
  end
end
