defmodule KuToDo.Tasks do
  @moduledoc "Everyone with access to a list can administer it."
  alias KuToDo.{Accounts, Repo}

  @denied {:error, "List unavailable."}
  @icons [
    {"", "No icon"},
    {"🏠", "Home"},
    {"💼", "Work"},
    {"🛒", "Shopping"},
    {"✈️", "Travel"},
    {"📚", "Study"},
    {"🌱", "Garden"},
    {"🍽️", "Meals"},
    {"🎯", "Goals"},
    {"🎉", "Events"},
    {"💡", "Ideas"},
    {"❤️", "Health"}
  ]

  def icons, do: @icons

  @doc "Pass a task ID to load only its note and subtasks, or nil for just the list rows."
  def workspace(user_id, selected \\ nil, detail \\ :all) when is_integer(user_id) do
    {:ok, result} =
      Repo.transact(fn ->
        lists = visible_lists(user_id)

        # Only fetch data for a list from the authorized result, never the supplied ID directly.
        case Enum.find(lists, &(&1.id == selected)) || List.first(lists) do
          nil ->
            {:ok, %{lists: [], active: nil, members: [], pictures: %{}, tasks: []}}

          active ->
            members = members(active.id)

            {:ok,
             %{
               lists: lists,
               active: active,
               members: Enum.map(members, &elem(&1, 0)),
               pictures: Map.new(members),
               tasks: tasks(active.id, user_id, detail)
             }}
        end
      end)

    result
  end

  def visible_lists(user_id) when is_integer(user_id) do
    sql = """
    SELECT l.id, l.name, l.icon, u.username, l.owner_id, l.starred,
           EXISTS (SELECT 1 FROM memberships WHERE list_id = l.id)
    FROM lists l JOIN users u ON u.id = l.owner_id
    WHERE l.owner_id = ?1 OR l.id IN (SELECT list_id FROM memberships WHERE user_id = ?1)
    ORDER BY l.starred DESC, l.position NULLS LAST, l.id
    """

    for [id, name, icon, owner, owner_id, starred, shared] <- Repo.query!(sql, [user_id]).rows do
      %{
        id: id,
        name: name,
        icon: icon,
        owner: owner,
        mine: user_id == owner_id,
        shared: shared == 1,
        starred: starred == 1
      }
    end
  end

  @member_ids """
  SELECT owner_id AS user_id FROM lists WHERE id = ?1
  UNION ALL SELECT user_id FROM memberships WHERE list_id = ?1
  """

  defp member?(list, user) do
    Repo.query!("SELECT 1 WHERE ?2 IN (#{@member_ids})", [list, user]).rows == [[1]]
  end

  defp members(list_id) do
    sql = """
    SELECT u.username, COALESCE(p.key, '') FROM users u
    JOIN (#{@member_ids}) m ON u.id = m.user_id
    LEFT JOIN profile_pictures p ON p.user_id = u.id
    ORDER BY u.username
    """

    for [username, picture] <- Repo.query!(sql, [list_id]).rows, do: {username, picture}
  end

  # New tasks precede manually ordered rows.
  @task_order "t.starred DESC, t.position NULLS FIRST, t.id DESC"

  defp tasks(list_id, user_id, detail) do
    all = if detail in [:all, :sync], do: 1, else: 0
    # Keep the creator's local IDs stable across acknowledgements and reloads.
    alias_user = if detail == :sync, do: user_id
    task_id = if is_integer(detail), do: detail

    sql = """
    SELECT COALESCE(parent.operation, t.parent_id), COALESCE(r.operation, t.id),
           t.title, t.done, u.username, t.starred,
           t.due_date, t.due_time, CASE WHEN ? OR t.id = ? THEN t.note END, t.created_at, t.done_at
    FROM tasks t
    LEFT JOIN users u ON u.id = t.assignee_id
    LEFT JOIN sync_receipts r ON r.task_id = t.id AND r.user_id = ?
    LEFT JOIN sync_receipts parent ON parent.task_id = t.parent_id AND parent.user_id = ?
    WHERE t.list_id = ? AND (? OR t.parent_id IS NULL OR t.parent_id = ?)
    ORDER BY #{@task_order}
    """

    rows =
      Repo.query!(sql, [all, task_id, alias_user, alias_user, list_id, all, task_id]).rows

    groups =
      Enum.group_by(rows, &hd/1, fn row ->
        [_, id, title, done, assignee, starred, due_date, due_time, note, created_at, done_at] =
          row

        %{
          id: id,
          title: title,
          done: done == 1,
          created_at: created_at,
          done_at: done_at,
          assignee: assignee,
          starred: starred == 1,
          due_date: due_date,
          due_time: due_time,
          note: note
        }
      end)

    for task <- Map.get(groups, nil, []) do
      Map.put(task, :subtasks, Map.get(groups, task.id, []))
    end
  end

  def list_name(value), do: text(value, 60)
  def task_title(value), do: text(value, 200)
  def imported_title(value), do: text(value, 255)

  def create_list(user_id, name) when is_integer(user_id) do
    with {:ok, name} <- list_name(name) do
      [[id]] =
        Repo.query!("INSERT INTO lists (owner_id, name) VALUES (?, ?) RETURNING id", [
          user_id,
          name
        ]).rows

      {:ok, id}
    end
  end

  def edit(user_id, list_id, change) when is_integer(user_id) and is_integer(list_id) do
    # Take the SQLite write lock before checking membership, including for revocations.
    Repo.transact(
      fn ->
        if member?(list_id, user_id), do: apply_change(list_id, change, user_id), else: @denied
      end,
      mode: :immediate
    )
  end

  def edit(_, _, _), do: @denied

  defp apply_change(list, {:add, title}, user),
    do: apply_change(list, {:add, title, System.system_time(:second)}, user)

  defp apply_change(list_id, {:add, title, at}, _) do
    with {:ok, title} <- task_title(title) do
      sql = "INSERT INTO tasks (list_id, title, created_at) VALUES (?, ?, ?)"
      Repo.query!(sql, [list_id, title, at])
      {:ok, list_id}
    end
  end

  defp apply_change(list, {:add_subtask, id, title}, user),
    do: apply_change(list, {:add_subtask, id, title, System.system_time(:second)}, user)

  defp apply_change(list_id, {:add_subtask, parent_id, title, at}, _)
       when is_integer(parent_id) do
    with {:ok, title} <- task_title(title) do
      sql = """
      INSERT INTO tasks (list_id, parent_id, title, created_at)
      SELECT list_id, id, ?, ? FROM tasks WHERE list_id = ? AND id = ? AND parent_id IS NULL
      """

      case Repo.query!(sql, [title, at, list_id, parent_id]).num_rows do
        1 -> {:ok, list_id}
        _ -> @denied
      end
    end
  end

  defp apply_change(list_id, {:set_due_date, id, value}, _) when is_integer(id) do
    with {:ok, date, time} <- parse_due(value) do
      sql = "UPDATE tasks SET due_date = ?, due_time = ? WHERE list_id = ? AND id = ?"

      case Repo.query!(sql, [date, time, list_id, id]).num_rows do
        1 -> {:ok, list_id}
        _ -> @denied
      end
    else
      _ -> {:error, "Use YYYY-MM-DD or YYYY-MM-DDTHH:mm for the due date."}
    end
  end

  defp apply_change(list_id, {:save_note, id, note}, _) when is_integer(id) do
    if is_binary(note) and byte_size(note) <= 16_000 and String.valid?(note) and
         String.length(note) <= 4000 do
      sql = "UPDATE tasks SET note = ? WHERE list_id = ? AND id = ? AND parent_id IS NULL"

      case Repo.query!(sql, [note, list_id, id]).num_rows do
        1 -> {:ok, list_id}
        _ -> @denied
      end
    else
      {:error, "Use up to 4,000 characters for the note."}
    end
  end

  defp apply_change(list, {:task_order, id, target, side}, _) when is_integer(id) do
    sql = """
    SELECT t.id, t.starred FROM tasks t
    WHERE t.list_id = ?1 AND t.parent_id IS NULL
    AND t.done = (SELECT done FROM tasks WHERE list_id = ?1 AND id = ?2)
    ORDER BY #{@task_order}
    """

    rows =
      for [task, star] <- Repo.query!(sql, [list, id]).rows, do: %{id: task, starred: star}

    case KuToDo.ListOrder.move(rows, id, target, side) do
      nil ->
        {:error, "Tasks changed or unavailable. Check your task order."}

      ordered ->
        sql = """
        UPDATE tasks SET position = j.key FROM json_each(?) j
        WHERE tasks.id = j.value AND tasks.position IS NOT j.key
        """

        Repo.query!(sql, [Jason.encode!(Enum.map(ordered, & &1.id))])
        {:ok, list}
    end
  end

  defp apply_change(list, {:list_order, id, target, side}, user) do
    case KuToDo.ListOrder.move(visible_lists(user), id, target, side) do
      nil ->
        {:error, "Lists changed or unavailable. Check your list order."}

      _ordered ->
        # Both endpoints are visible and in the same star group. Insert into
        # the global order, preserving the relative order of every other row.
        sql = """
        WITH ranked AS (
          SELECT id, row_number() OVER (ORDER BY position NULLS LAST, id) AS rank
          FROM lists WHERE starred = (SELECT starred FROM lists WHERE id = ?1)
        ), moved AS (
          SELECT id, CASE WHEN id = ?1 THEN (SELECT rank FROM ranked WHERE id = ?2) * 2 + ?3
                          ELSE rank * 2 END AS sort_key FROM ranked
        ), ordered AS (
          SELECT id, row_number() OVER (ORDER BY sort_key) AS rank FROM moved
        )
        UPDATE lists SET position = ordered.rank FROM ordered
        WHERE lists.id = ordered.id AND lists.position IS NOT ordered.rank
        """

        Repo.query!(sql, [id, target, if(side == "before", do: -1, else: 1)])
        {:ok, list}
    end
  end

  defp apply_change(list_id, :star_list, _) do
    Repo.query!("UPDATE lists SET starred = NOT starred WHERE id = ?", [list_id])
    {:ok, list_id}
  end

  defp apply_change(list_id, {:star_task, id}, _) when is_integer(id) do
    change_one("UPDATE tasks SET starred = NOT starred WHERE list_id = ? AND id = ?", list_id, id)
  end

  defp apply_change(list_id, {:assign, id, ""}, _) when is_integer(id) do
    change_one("UPDATE tasks SET assignee_id = NULL WHERE list_id = ? AND id = ?", list_id, id)
  end

  defp apply_change(list_id, {:assign, id, username}, _) when is_integer(id) do
    sql = """
    UPDATE tasks SET assignee_id = u.id FROM users u
    WHERE tasks.list_id = ?1 AND tasks.id = ?2 AND u.username = ?3 AND u.id IN (#{@member_ids})
    """

    case Repo.query!(sql, [list_id, id, Accounts.normalize(username)]).num_rows do
      1 -> {:ok, list_id}
      _ -> {:error, "Choose a current member of this list."}
    end
  end

  defp apply_change(list_id, {:icon, icon}, _) do
    if List.keymember?(@icons, icon, 0) do
      Repo.query!("UPDATE lists SET icon = ? WHERE id = ?", [icon, list_id])
      {:ok, list_id}
    else
      {:error, "Choose a list icon."}
    end
  end

  defp apply_change(list_id, {:sync, operation}, user) do
    KuToDo.Sync.run(user, list_id, operation, &apply_change(list_id, &1, user))
  end

  defp apply_change(list, {:done, id, value}, user),
    do: apply_change(list, {:done, id, value, System.system_time(:second)}, user)

  defp apply_change(list_id, {:done, id, value, at}, _) when is_boolean(value) do
    sql = """
    UPDATE tasks SET done = ?1, done_at = CASE
      WHEN ?1 = 0 THEN NULL
      WHEN done = 1 THEN done_at
      ELSE MAX(COALESCE(created_at, 0), ?2) END
    WHERE list_id = ?3 AND id = ?4
    """

    case Repo.query!(sql, [if(value, do: 1, else: 0), at, list_id, id]).num_rows do
      1 -> {:ok, list_id}
      _ -> @denied
    end
  end

  defp apply_change(list_id, {:starred, id, value}, _) when is_boolean(value) do
    sql = "UPDATE tasks SET starred = ? WHERE list_id = ? AND id = ?"

    case Repo.query!(sql, [if(value, do: 1, else: 0), list_id, id]).num_rows do
      1 -> {:ok, list_id}
      _ -> @denied
    end
  end

  defp apply_change(list_id, {:toggle, id}, _) when is_integer(id) do
    sql = """
    UPDATE tasks SET done = NOT done, done_at = CASE WHEN done = 0 THEN unixepoch() END
    WHERE list_id = ? AND id = ?
    """

    change_one(sql, list_id, id)
  end

  defp apply_change(list, {kind, id, target}, user)
       when kind in [:move, :clone] and is_integer(id) and is_integer(target) and target != list do
    root = "SELECT 1 FROM tasks WHERE list_id = ? AND id = ? AND parent_id IS NULL"

    if member?(target, user) and Repo.query!(root, [list, id]).rows == [[1]] do
      transfer(kind, list, id, target)
      {:ok, list}
    else
      @denied
    end
  end

  defp apply_change(list_id, {:delete, id}, _) when is_integer(id) do
    # A collaborator may have added a subtask since the last refresh.
    sql = """
    DELETE FROM tasks WHERE list_id = ? AND id = ?
    AND NOT EXISTS (SELECT 1 FROM tasks child WHERE child.parent_id = tasks.id)
    """

    change_one(sql, list_id, id)
  end

  defp apply_change(list_id, {:delete_tree, id}, _) when is_integer(id) do
    change_one("DELETE FROM tasks WHERE list_id = ? AND id = ?", list_id, id)
  end

  defp apply_change(list_id, {:rename, name}, _) do
    with {:ok, name} <- list_name(name) do
      Repo.query!("UPDATE lists SET name = ? WHERE id = ?", [name, list_id])
      {:ok, list_id}
    end
  end

  defp apply_change(list_id, :clear_completed, _) do
    # Promote open steps so the parent deletion doesn't cascade to them.
    sql = """
    UPDATE tasks SET parent_id = NULL
    WHERE list_id = ? AND done = 0 AND parent_id IN
      (SELECT id FROM tasks WHERE list_id = ? AND done = 1)
    """

    Repo.query!(sql, [list_id, list_id])
    Repo.query!("DELETE FROM tasks WHERE list_id = ? AND done = 1", [list_id])
    {:ok, list_id}
  end

  defp apply_change(list_id, :remove_list, _) do
    Repo.query!("DELETE FROM lists WHERE id = ?", [list_id])
    {:ok, nil}
  end

  defp apply_change(list_id, {:share, name}, _) do
    sql = """
    INSERT INTO memberships (list_id, user_id)
    SELECT ?1, id FROM users WHERE username = ?2 AND id != (SELECT owner_id FROM lists WHERE id = ?1)
    ON CONFLICT DO NOTHING
    """

    case Repo.query!(sql, [list_id, Accounts.normalize(name)]).num_rows do
      1 -> {:ok, list_id}
      _ -> {:error, "Choose another registered user who doesn't already have access."}
    end
  end

  defp apply_change(list_id, {:revoke, name}, user_id) do
    sql = "SELECT id FROM users WHERE username = ? AND id != ?"

    case Repo.query!(sql, [Accounts.normalize(name), user_id]).rows do
      [[target]] ->
        # If removing the original owner, swap storage roles first. Only the departing
        # user's membership should fire the trigger that clears assignments.
        transfer = "UPDATE lists SET owner_id = ? WHERE id = ? AND owner_id = ?"

        if Repo.query!(transfer, [user_id, list_id, target]).num_rows == 1 do
          Repo.query!("UPDATE memberships SET user_id = ? WHERE list_id = ? AND user_id = ?", [
            target,
            list_id,
            user_id
          ])
        end

        change_one("DELETE FROM memberships WHERE list_id = ? AND user_id = ?", list_id, target)

      [] ->
        @denied
    end
  end

  defp apply_change(_, _, _), do: @denied

  # Only destination members may retain an assignment.
  @assignee "CASE WHEN assignee_id IN (#{@member_ids}) THEN assignee_id END"

  defp transfer(:move, list, id, target) do
    sql = """
    UPDATE tasks SET list_id = ?1, position = NULL, assignee_id = #{@assignee}
    WHERE list_id = ?2 AND (id = ?3 OR parent_id = ?3)
    """

    Repo.query!(sql, [target, list, id])
  end

  defp transfer(:clone, list, id, target) do
    parent = """
    INSERT INTO tasks (list_id, title, note, due_date, due_time, done, assignee_id, created_at, done_at)
    SELECT ?1, title, note, due_date, due_time, done, #{@assignee}, unixepoch(), CASE WHEN done THEN unixepoch() END FROM tasks
    WHERE list_id = ?2 AND id = ?3 RETURNING id
    """

    [[copy]] = Repo.query!(parent, [target, list, id]).rows

    steps = """
    INSERT INTO tasks (list_id, title, note, due_date, due_time, done, assignee_id, parent_id, created_at, done_at)
    SELECT ?1, title, note, due_date, due_time, done, #{@assignee}, ?4, unixepoch(), CASE WHEN done THEN unixepoch() END FROM tasks
    WHERE list_id = ?2 AND parent_id = ?3 ORDER BY id
    """

    Repo.query!(steps, [target, list, id, copy])
  end

  defp change_one(sql, list_id, value) do
    case Repo.query!(sql, [list_id, value]).num_rows do
      1 -> {:ok, list_id}
      _ -> @denied
    end
  end

  defp parse_due(""), do: {:ok, nil, nil}

  defp parse_due(<<date::binary-size(10), "T", time::binary-size(5)>>) do
    with {:ok, ^date, nil} <- parse_due(date),
         {:ok, _} <- Time.from_iso8601(time <> ":00") do
      {:ok, date, time}
    end
  end

  defp parse_due(<<date::binary-size(10)>>) do
    with {:ok, %Date{year: year}} when year > 0 <- Date.from_iso8601(date) do
      {:ok, date, nil}
    end
  end

  defp parse_due(_), do: :error

  defp text(value, limit) do
    with true <- is_binary(value) and byte_size(value) <= 4096 and String.valid?(value),
         text = String.trim(value),
         true <- String.length(text) in 1..limit do
      {:ok, text}
    else
      _ -> {:error, "Enter between 1 and #{limit} characters."}
    end
  end
end
