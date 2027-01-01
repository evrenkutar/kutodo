defmodule KuToDo.Sync do
  @moduledoc "Ordered offline edits. Each receipt and its change commit under the same list write lock."
  alias KuToDo.{Repo, Tasks}

  @invalid {:error, "Invalid offline edit."}
  @conflict {:error, "Task changed or unavailable. Check the current list."}

  def push(user, list, operations) do
    for op <- operations, {:error, reason} <- [Tasks.edit(user, list, {:sync, op})] do
      %{message: reason, key: op["key"]}
    end
  end

  # Tasks.edit has checked the membership and holds SQLite's immediate transaction.
  def run(user, list, %{"key" => key, "kind" => kind} = op, edit)
      when is_binary(key) and byte_size(key) == 36 do
    sql = "INSERT INTO sync_receipts (user_id, operation) VALUES (?, ?) ON CONFLICT DO NOTHING"

    if Repo.query!(sql, [user, key]).num_rows == 0 do
      {:ok, list}
    else
      with {:ok, change} <- change(user, list, op),
           {:ok, ^list} <- edit.(change) do
        if kind in ["add", "step"] do
          # The task insert was the last insert on this transaction's connection.
          Repo.query!(
            "UPDATE sync_receipts SET task_id = last_insert_rowid() WHERE user_id = ? AND operation = ?",
            [user, key]
          )
        end

        {:ok, list}
      end
    end
  end

  def run(_, _, _, _), do: @invalid

  defp occurred_at(op) do
    now = System.system_time(:second)

    case op["occurred_at"] do
      at when is_integer(at) and at > 0 -> min(at, now)
      _ -> now
    end
  end

  defp change(_, _, %{"kind" => "add", "value" => title} = op),
    do: {:ok, {:add, title, occurred_at(op)}}

  defp change(_, _, %{"kind" => "list_order", "id" => id, "value" => [target, side]})
       when is_integer(id) and is_integer(target) and side in ["before", "after"],
       do: {:ok, {:list_order, id, target, side}}

  defp change(user, _, %{"kind" => "task_order", "id" => source, "value" => [target, side]})
       when side in ["before", "after"] do
    with {:ok, id} <- resolve(user, source),
         {:ok, destination} <- resolve(user, target) do
      {:ok, {:task_order, id, destination, side}}
    end
  end

  defp change(user, list, %{"id" => ref, "kind" => kind, "value" => value} = op) do
    with {:ok, id} <- resolve(user, ref) do
      case kind do
        "step" ->
          {:ok, {:add_subtask, id, value, occurred_at(op)}}

        "done" when is_boolean(value) ->
          {:ok, {:done, id, value, occurred_at(op)}}

        "set_due_date" when is_binary(value) ->
          {:ok, {:set_due_date, id, value}}

        "starred" when is_boolean(value) ->
          {:ok, {:starred, id, value}}

        "assign" when is_binary(value) ->
          {:ok, {:assign, id, value}}

        "note" when is_binary(value) ->
          case Repo.query!("SELECT note FROM tasks WHERE list_id = ? AND id = ?", [list, id]).rows do
            [[note]] when note == value ->
              {:ok, {:save_note, id, value}}

            [[note]] ->
              if note == op["base"],
                do: {:ok, {:save_note, id, value}},
                else:
                  {:error, "Note changed elsewhere. Copy your local version before dismissing."}

            _ ->
              @conflict
          end

        action
        when action in ["move", "clone"] and is_integer(value) and
               value > 0 and value <= 9_007_199_254_740_991 ->
          # Don't send a collaborator's unseen note or new steps to a different list.
          sql = "SELECT note FROM tasks WHERE list_id = ? AND id = ?"

          with [note, steps] when is_list(steps) <- op["base"],
               [[^note]] <- Repo.query!(sql, [list, id]).rows,
               true <- same_children?(user, list, id, steps) do
            {:ok, {if(action == "move", do: :move, else: :clone), id, value}}
          else
            _ -> @conflict
          end

        "delete" when value == [] ->
          {:ok, {:delete, id}}

        "delete" when is_list(value) ->
          # Never cascade a deletion onto new subtasks the user didn't confirm.
          if same_children?(user, list, id, value),
            do: {:ok, {:delete_tree, id}},
            else: @conflict

        _ ->
          @invalid
      end
    end
  end

  defp change(_, _, _), do: @invalid

  defp same_children?(user, list, id, refs) do
    sql = "SELECT id FROM tasks WHERE list_id = ? AND parent_id = ? ORDER BY id"
    children = Repo.query!(sql, [list, id]).rows
    expected = Enum.map(refs, &resolve(user, &1)) |> Enum.sort()
    expected == Enum.map(children, fn [child] -> {:ok, child} end)
  end

  defp resolve(_, id) when is_integer(id) and id > 0 and id <= 9_007_199_254_740_991,
    do: {:ok, id}

  defp resolve(user, ref) when is_binary(ref) do
    case Repo.query!("SELECT task_id FROM sync_receipts WHERE user_id = ? AND operation = ?", [
           user,
           ref
         ]).rows do
      [[id]] when is_integer(id) -> {:ok, id}
      _ -> @conflict
    end
  end

  defp resolve(_, _), do: @invalid
end
