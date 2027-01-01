defmodule KuToDo.Repo.Migrations.CreateTaskPositions do
  use Ecto.Migration

  def change do
    create table(:task_positions, primary_key: false) do
      add :user_id, references(:users, on_delete: :delete_all), primary_key: true
      add :task_id, references(:tasks, on_delete: :delete_all), primary_key: true
      add :position, :integer, null: false
    end

    create index(:task_positions, [:task_id])

    execute """
            CREATE TRIGGER clear_member_task_positions AFTER DELETE ON memberships
            BEGIN
              DELETE FROM task_positions WHERE user_id = OLD.user_id
              AND task_id IN (SELECT id FROM tasks WHERE list_id = OLD.list_id);
            END
            """,
            "DROP TRIGGER clear_member_task_positions"
  end
end
