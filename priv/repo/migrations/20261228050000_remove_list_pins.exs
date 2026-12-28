defmodule KuToDo.Repo.Migrations.RemoveListPins do
  use Ecto.Migration

  def up do
    execute "DROP TRIGGER clear_member_pin"
    drop table(:list_pins)
  end

  def down do
    create table(:list_pins) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :list_id, references(:lists, on_delete: :delete_all), null: false
    end

    create unique_index(:list_pins, [:user_id, :list_id])

    execute """
    CREATE TRIGGER clear_member_pin AFTER DELETE ON memberships
    BEGIN
      DELETE FROM list_pins WHERE user_id = OLD.user_id AND list_id = OLD.list_id;
    END
    """
  end
end
