defmodule KuToDo.Repo.Migrations.AddTaskDueTimes do
  use Ecto.Migration

  def change do
    alter table(:tasks) do
      add :due_time, :text
    end
  end
end
