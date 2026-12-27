defmodule KuToDo.Repo.Migrations.AddStarsIconsAndAssignees do
  use Ecto.Migration

  def change do
    alter table(:lists) do
      add :icon, :string, null: false, default: ""
    end

    alter table(:tasks) do
      add :assignee_id, references(:users, on_delete: :nilify_all)
    end

    create table(:list_stars, primary_key: false) do
      add :list_id, references(:lists, on_delete: :delete_all), primary_key: true
      add :user_id, references(:users, on_delete: :delete_all), primary_key: true
    end

    create table(:task_stars, primary_key: false) do
      add :task_id, references(:tasks, on_delete: :delete_all), primary_key: true
      add :user_id, references(:users, on_delete: :delete_all), primary_key: true
    end

    execute """
            CREATE TRIGGER clear_member_activity AFTER DELETE ON memberships
            BEGIN
              UPDATE tasks SET assignee_id = NULL
              WHERE list_id = OLD.list_id AND assignee_id = OLD.user_id;
              DELETE FROM list_stars WHERE list_id = OLD.list_id AND user_id = OLD.user_id;
              DELETE FROM task_stars WHERE user_id = OLD.user_id
              AND task_id IN (SELECT id FROM tasks WHERE list_id = OLD.list_id);
            END
            """,
            "DROP TRIGGER clear_member_activity"
  end
end
