defmodule KuToDo.Repo.Migrations.ShareStarsAndOrder do
  use Ecto.Migration

  def up do
    for table_name <- [:lists, :tasks] do
      alter table(table_name) do
        add :starred, :boolean, null: false, default: false
        add :position, :integer
      end
    end

    # Keep any star. Prefer the owner's rank, then the lowest member ID
    # with a saved rank. The normal ID tie-break handles merged ranks.
    execute """
    UPDATE lists SET starred = EXISTS(SELECT 1 FROM list_stars WHERE list_id = lists.id),
      position = (SELECT p.position FROM list_positions p JOIN lists l ON l.id = p.list_id
                  WHERE p.list_id = lists.id ORDER BY p.user_id = l.owner_id DESC, p.user_id LIMIT 1)
    """

    execute """
    UPDATE tasks SET starred = EXISTS(SELECT 1 FROM task_stars WHERE task_id = tasks.id),
      position = (SELECT p.position FROM task_positions p JOIN lists l ON l.id = tasks.list_id
                  WHERE p.task_id = tasks.id ORDER BY p.user_id = l.owner_id DESC, p.user_id LIMIT 1)
    """

    execute "DROP TRIGGER clear_member_position"
    execute "DROP TRIGGER clear_member_task_positions"
    execute "DROP TRIGGER clear_member_activity"

    execute """
    CREATE TRIGGER clear_member_activity AFTER DELETE ON memberships BEGIN
      UPDATE tasks SET assignee_id = NULL
      WHERE list_id = OLD.list_id AND assignee_id = OLD.user_id;
    END
    """

    drop table(:task_positions)
    drop table(:list_positions)
    drop table(:task_stars)
    drop table(:list_stars)
  end

  def down do
    # Project shared values onto each current member on downgrade.
    for {kind, source, list_id} <- [{"list", "lists", "s.id"}, {"task", "tasks", "s.list_id"}] do
      for {suffix, extra, condition} <- [
            {"stars", "", "s.starred"},
            {"positions", ", s.position", "s.position IS NOT NULL"}
          ] do
        table_name = "#{kind}_#{suffix}"
        field = "#{kind}_id"
        column = if suffix == "positions", do: "position INTEGER NOT NULL,", else: ""

        execute """
        CREATE TABLE #{table_name} (
          #{field} INTEGER NOT NULL REFERENCES #{source}(id) ON DELETE CASCADE,
          user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          #{column} PRIMARY KEY (#{field}, user_id))
        """

        execute """
        INSERT INTO #{table_name}
        SELECT s.id, m.user_id #{extra} FROM #{source} s JOIN (
          SELECT id AS list_id, owner_id AS user_id FROM lists
          UNION ALL SELECT list_id, user_id FROM memberships
        ) m ON m.list_id = #{list_id} WHERE #{condition}
        """
      end
    end

    create index(:task_positions, [:task_id])
    execute "DROP TRIGGER clear_member_activity"

    execute """
    CREATE TRIGGER clear_member_activity AFTER DELETE ON memberships BEGIN
      UPDATE tasks SET assignee_id = NULL WHERE list_id = OLD.list_id AND assignee_id = OLD.user_id;
      DELETE FROM list_stars WHERE user_id = OLD.user_id AND list_id = OLD.list_id;
      DELETE FROM task_stars WHERE user_id = OLD.user_id
      AND task_id IN (SELECT id FROM tasks WHERE list_id = OLD.list_id);
    END
    """

    execute """
    CREATE TRIGGER clear_member_position AFTER DELETE ON memberships BEGIN
      DELETE FROM list_positions WHERE user_id = OLD.user_id AND list_id = OLD.list_id;
    END
    """

    execute """
    CREATE TRIGGER clear_member_task_positions AFTER DELETE ON memberships BEGIN
      DELETE FROM task_positions WHERE user_id = OLD.user_id
      AND task_id IN (SELECT id FROM tasks WHERE list_id = OLD.list_id);
    END
    """

    for table_name <- [:lists, :tasks] do
      execute "ALTER TABLE #{table_name} DROP COLUMN position"
      execute "ALTER TABLE #{table_name} DROP COLUMN starred"
    end
  end
end
