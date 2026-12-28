defmodule KuToDo.Repo.Migrations.AddSubtasks do
  use Ecto.Migration

  def change do
    alter table(:tasks) do
      add :parent_id, references(:tasks, on_delete: :delete_all)
    end

    create index(:tasks, [:parent_id])
  end
end
