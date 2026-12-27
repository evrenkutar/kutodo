defmodule KuToDo.Repo do
  use Ecto.Repo, otp_app: :kutodo, adapter: Ecto.Adapters.SQLite3
end
