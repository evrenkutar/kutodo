defmodule KuToDo.Repo.Migrations.CreateListPositions do
  use Ecto.Migration

  def change do
    create table(:list_positions, primary_key: false) do
      add :user_id, references(:users, on_delete: :delete_all), primary_key: true
      add :list_id, references(:lists, on_delete: :delete_all), primary_key: true
      add :position, :integer, null: false
    end

    execute """
            CREATE TRIGGER clear_member_position AFTER DELETE ON memberships
            BEGIN
              DELETE FROM list_positions WHERE user_id = OLD.user_id AND list_id = OLD.list_id;
            END
            """,
            "DROP TRIGGER clear_member_position"
  end
end
