defmodule KuToDo.Repo.Migrations.AddTaskNotes do
  use Ecto.Migration

  def change do
    alter table(:tasks) do
      add :note, :text, null: false, default: ""
    end
  end
end
