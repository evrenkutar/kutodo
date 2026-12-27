defmodule KuToDo.Tasks do
  @moduledoc "Access to a list is limited to its owner and current members."
  alias KuToDo.{Accounts, Repo}

  @denied {:error, "List unavailable."}

  def workspace(user_id, selected \\ nil) when is_integer(user_id) do
    {:ok, result} =
      Repo.transact(fn ->
        sql = """
        SELECT l.id, l.name, u.username, l.owner_id, EXISTS (
          SELECT 1 FROM memberships WHERE list_id = l.id
        ) FROM lists l JOIN users u ON u.id = l.owner_id
        WHERE l.owner_id = ? OR l.id IN (SELECT list_id FROM memberships WHERE user_id = ?)
        ORDER BY l.id
        """

        lists =
          for [id, name, owner, owner_id, shared] <- Repo.query!(sql, [user_id, user_id]).rows do
            %{id: id, name: name, owner: owner, mine: user_id == owner_id, shared: shared == 1}
          end

        # Only fetch data for a list from the authorized result, never the supplied ID directly.
        case Enum.find(lists, &(&1.id == selected)) || List.first(lists) do
          nil ->
            {:ok, %{lists: [], active: nil, members: [], tasks: []}}

          active ->
            members = if active.mine, do: members(active.id), else: []
            {:ok, %{lists: lists, active: active, members: members, tasks: tasks(active.id)}}
        end
      end)

    result
  end

  defp members(list_id) do
    sql =
      "SELECT username FROM users JOIN memberships m ON users.id = m.user_id WHERE m.list_id = ? ORDER BY username"

    for [username] <- Repo.query!(sql, [list_id]).rows, do: username
  end

  defp tasks(list_id) do
    sql = "SELECT id, title, done FROM tasks WHERE list_id = ? ORDER BY id DESC"

    for [id, title, done] <- Repo.query!(sql, [list_id]).rows,
        do: %{id: id, title: title, done: done == 1}
  end

  def create_list(user_id, name) when is_integer(user_id) do
    with {:ok, name} <- text(name, 60) do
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
    with {:ok, title} <- text(title, 200) do
      Repo.query!("INSERT INTO tasks (list_id, title) VALUES (?, ?)", [list_id, title])
      {:ok, list_id}
    end
  end

  defp apply_change(list_id, {:toggle, id}, _, _) when is_integer(id) do
    change_one("UPDATE tasks SET done = NOT done WHERE list_id = ? AND id = ?", list_id, id)
  end

  defp apply_change(list_id, {:delete, id}, _, _) when is_integer(id) do
    change_one("DELETE FROM tasks WHERE list_id = ? AND id = ?", list_id, id)
  end

  defp apply_change(list_id, {:rename, name}, true, _) do
    with {:ok, name} <- text(name, 60) do
      Repo.query!("UPDATE lists SET name = ? WHERE id = ?", [name, list_id])
      {:ok, list_id}
    end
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
