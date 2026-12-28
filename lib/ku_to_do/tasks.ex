defmodule KuToDo.Tasks do
  @moduledoc "Access to a list is limited to its owner and current members."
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

  def workspace(user_id, selected \\ nil) when is_integer(user_id) do
    {:ok, result} =
      Repo.transact(fn ->
        lists = lists_for(user_id)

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
               tasks: tasks(active.id, user_id)
             }}
        end
      end)

    result
  end

  def lists_for(user_id) when is_integer(user_id) do
    sql = """
    SELECT l.id, l.name, l.icon, u.username, l.owner_id, s.user_id IS NOT NULL AS starred,
           p.id, EXISTS (SELECT 1 FROM memberships WHERE list_id = l.id)
    FROM lists l JOIN users u ON u.id = l.owner_id
    LEFT JOIN list_stars s ON s.list_id = l.id AND s.user_id = ?1
    LEFT JOIN list_pins p ON p.list_id = l.id AND p.user_id = ?1
    WHERE l.owner_id = ?1 OR l.id IN (SELECT list_id FROM memberships WHERE user_id = ?1)
    ORDER BY p.id DESC NULLS LAST, starred DESC, l.id
    """

    for [id, name, icon, owner, owner_id, starred, pin, shared] <-
          Repo.query!(sql, [user_id]).rows do
      %{
        id: id,
        name: name,
        icon: icon,
        owner: owner,
        mine: user_id == owner_id,
        shared: shared == 1,
        pinned: not is_nil(pin),
        starred: starred == 1
      }
    end
  end

  defp members(list_id) do
    sql = """
    SELECT u.username, COALESCE(p.key, '') FROM users u
    JOIN memberships m ON u.id = m.user_id
    LEFT JOIN profile_pictures p ON p.user_id = u.id
    WHERE m.list_id = ? ORDER BY u.username
    """

    for [username, picture] <- Repo.query!(sql, [list_id]).rows, do: {username, picture}
  end

  defp tasks(list_id, user_id) do
    sql = """
    SELECT t.parent_id, t.id, t.title, t.done, u.username, s.user_id IS NOT NULL AS starred
    FROM tasks t
    LEFT JOIN users u ON u.id = t.assignee_id
    LEFT JOIN task_stars s ON s.task_id = t.id AND s.user_id = ?
    WHERE t.list_id = ? ORDER BY starred DESC, t.id DESC
    """

    rows = Repo.query!(sql, [user_id, list_id]).rows

    groups =
      Enum.group_by(rows, &hd/1, fn [_, id, title, done, assignee, starred] ->
        %{id: id, title: title, done: done == 1, assignee: assignee, starred: starred == 1}
      end)

    for task <- Map.get(groups, nil, []) do
      Map.put(task, :subtasks, Map.get(groups, task.id, []))
    end
  end

  def list_name(value), do: text(value, 60)
  def task_title(value), do: text(value, 200)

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
        sql = """
        SELECT owner_id FROM lists WHERE id = ? AND
          (owner_id = ? OR EXISTS (SELECT 1 FROM memberships WHERE list_id = ? AND user_id = ?))
        """

        case Repo.query!(sql, [list_id, user_id, list_id, user_id]).rows do
          [[owner]] -> apply_change(list_id, change, owner == user_id, user_id)
          [] -> @denied
        end
      end,
      mode: :immediate
    )
  end

  def edit(_, _, _), do: @denied

  defp apply_change(list_id, {:add, title}, _, _) do
    with {:ok, title} <- task_title(title) do
      Repo.query!("INSERT INTO tasks (list_id, title) VALUES (?, ?)", [list_id, title])
      {:ok, list_id}
    end
  end

  defp apply_change(list_id, {:add_subtask, parent_id, title}, _, _) when is_integer(parent_id) do
    with {:ok, title} <- task_title(title) do
      sql = """
      INSERT INTO tasks (list_id, parent_id, title)
      SELECT list_id, id, ? FROM tasks WHERE list_id = ? AND id = ? AND parent_id IS NULL
      """

      case Repo.query!(sql, [title, list_id, parent_id]).num_rows do
        1 -> {:ok, list_id}
        _ -> @denied
      end
    end
  end

  defp apply_change(list_id, {:pin_list, true}, _, user_id) do
    Repo.query!("INSERT INTO list_pins (user_id, list_id) VALUES (?, ?) ON CONFLICT DO NOTHING", [
      user_id,
      list_id
    ])

    {:ok, list_id}
  end

  defp apply_change(list_id, {:pin_list, false}, _, user_id) do
    Repo.query!("DELETE FROM list_pins WHERE user_id = ? AND list_id = ?", [user_id, list_id])
    {:ok, list_id}
  end

  defp apply_change(list_id, :star_list, _, user_id) do
    toggle_star(:list, list_id, user_id)
    {:ok, list_id}
  end

  defp apply_change(list_id, {:star_task, id}, _, user_id) when is_integer(id) do
    case Repo.query!("SELECT id FROM tasks WHERE list_id = ? AND id = ?", [list_id, id]).rows do
      [[^id]] ->
        toggle_star(:task, id, user_id)
        {:ok, list_id}

      [] ->
        @denied
    end
  end

  defp apply_change(list_id, {:assign, id, ""}, _, _) when is_integer(id) do
    change_one("UPDATE tasks SET assignee_id = NULL WHERE list_id = ? AND id = ?", list_id, id)
  end

  defp apply_change(list_id, {:assign, id, username}, _, _) when is_integer(id) do
    sql = """
    UPDATE tasks SET assignee_id = m.user_id
    FROM memberships m JOIN users u ON u.id = m.user_id
    WHERE tasks.list_id = m.list_id AND tasks.list_id = ? AND tasks.id = ? AND u.username = ?
    """

    case Repo.query!(sql, [list_id, id, Accounts.normalize(username)]).num_rows do
      1 -> {:ok, list_id}
      _ -> {:error, "Choose a current member of this list."}
    end
  end

  defp apply_change(list_id, {:icon, icon}, true, _) do
    if List.keymember?(@icons, icon, 0) do
      Repo.query!("UPDATE lists SET icon = ? WHERE id = ?", [icon, list_id])
      {:ok, list_id}
    else
      {:error, "Choose a list icon."}
    end
  end

  defp apply_change(list_id, {:toggle, id}, _, _) when is_integer(id) do
    change_one("UPDATE tasks SET done = NOT done WHERE list_id = ? AND id = ?", list_id, id)
  end

  defp apply_change(list_id, {:delete, id}, _, _) when is_integer(id) do
    # A collaborator may have added a subtask since the last refresh.
    sql = """
    DELETE FROM tasks WHERE list_id = ? AND id = ?
    AND NOT EXISTS (SELECT 1 FROM tasks child WHERE child.parent_id = tasks.id)
    """

    change_one(sql, list_id, id)
  end

  defp apply_change(list_id, {:delete_tree, id}, _, _) when is_integer(id) do
    change_one("DELETE FROM tasks WHERE list_id = ? AND id = ?", list_id, id)
  end

  defp apply_change(list_id, {:rename, name}, true, _) do
    with {:ok, name} <- list_name(name) do
      Repo.query!("UPDATE lists SET name = ? WHERE id = ?", [name, list_id])
      {:ok, list_id}
    end
  end

  defp apply_change(list_id, :clear_completed, true, _) do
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

  defp apply_change(list_id, :remove_list, true, _) do
    Repo.query!("DELETE FROM lists WHERE id = ?", [list_id])
    {:ok, nil}
  end

  defp apply_change(list_id, {:share, name}, true, user_id) do
    sql =
      "INSERT INTO memberships (list_id, user_id) SELECT ?, id FROM users WHERE username = ? AND id != ? ON CONFLICT DO NOTHING"

    case Repo.query!(sql, [list_id, Accounts.normalize(name), user_id]).num_rows do
      1 -> {:ok, list_id}
      _ -> {:error, "Choose another registered user who doesn't already have access."}
    end
  end

  defp apply_change(list_id, {:revoke, name}, true, _) do
    change_one(
      "DELETE FROM memberships WHERE list_id = ? AND user_id = (SELECT id FROM users WHERE username = ?)",
      list_id,
      Accounts.normalize(name)
    )
  end

  defp apply_change(_, _, _, _), do: @denied

  defp toggle_star(kind, id, user_id) when kind in [:list, :task] do
    delete = "DELETE FROM #{kind}_stars WHERE #{kind}_id = ? AND user_id = ?"

    if Repo.query!(delete, [id, user_id]).num_rows == 0 do
      Repo.query!("INSERT INTO #{kind}_stars (#{kind}_id, user_id) VALUES (?, ?)", [id, user_id])
    end
  end

  defp change_one(sql, list_id, value) do
    case Repo.query!(sql, [list_id, value]).num_rows do
      1 -> {:ok, list_id}
      _ -> @denied
    end
  end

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
