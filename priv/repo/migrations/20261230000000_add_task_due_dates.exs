defmodule KuToDo.Repo.Migrations.AddTaskDueDates do
  use Ecto.Migration

  def change do
    alter table(:tasks) do
      add :due_date, :text
    end
  end
end
