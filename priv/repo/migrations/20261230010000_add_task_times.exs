defmodule KuToDo.Repo.Migrations.AddTaskTimes do
  use Ecto.Migration

  def change do
    alter table(:tasks) do
      add :created_at, :integer
      add :done_at, :integer
    end
  end
end
