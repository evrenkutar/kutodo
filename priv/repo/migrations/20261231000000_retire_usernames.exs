defmodule KuToDo.Repo.Migrations.RetireUsernames do
  use Ecto.Migration

  def change do
    create table(:retired_usernames, primary_key: false) do
      add :digest, :binary, primary_key: true
    end
  end
end
