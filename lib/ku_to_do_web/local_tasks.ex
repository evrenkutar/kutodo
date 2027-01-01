defmodule KuToDoWeb.LocalTasks do
  @moduledoc "Project queued task changes onto a confirmed board, including after a reload."

  # Render a bounded window per section. Tuple indexing avoids recursive list
  # traversal on the client, even when jumping straight to the last page.
  @page_size 40
  def pages(sections, positions) do
    Enum.map(sections, fn [done, rows] ->
      total = length(rows)
      last = max(1, div(total + @page_size - 1, @page_size))
      page = min(last, max(1, Map.get(positions, done, 1)))
      offset = (page - 1) * @page_size
      items = List.to_tuple(rows)
      indices = :lists.seq(offset, min(offset + @page_size, total) - 1)
      [done, Enum.map(indices, &elem(items, &1)), total, page, last]
    end)
  end

  # Use Hologram's iterative :lists ports for long lists. Enum.find's recursive
  # client implementation overflows the browser stack on large imports.
  def find(sections, id) do
    Enum.find_value(sections, fn [_, rows] ->
      :lists.foldl(fn row, found -> if row.id == id, do: row, else: found end, nil, rows)
    end)
  end

  def children(task),
    do: Enum.flat_map(task.subtasks, fn [_, rows] -> Enum.map(rows, & &1.id) end)

  def replay(%{kind: "list_order", id: id, value: [target, side]}, board) do
    ordered = KuToDo.ListOrder.move(board.lists, id, target, side)
    %{board | lists: ordered || board.lists}
  end

  def replay(%{kind: "task_order", id: id, value: [target, side]}, board) do
    source = find(board.tasks, id)
    destination = find(board.tasks, target)

    if source && destination && id != target && source.done == destination.done &&
         source.starred == destination.starred do
      tasks =
        Enum.map(board.tasks, fn [done, rows] ->
          ordered =
            :lists.foldl(
              fn row, acc ->
                cond do
                  row.id == id -> acc
                  row.id != target -> [row | acc]
                  side == "before" -> [row, source | acc]
                  true -> [source, row | acc]
                end
              end,
              [],
              rows
            )

          [done, :lists.reverse(ordered)]
        end)

      %{board | tasks: tasks}
    else
      board
    end
  end

  def replay(%{kind: "clone"}, board), do: board

  def replay(op, board) do
    tasks = update(board.tasks, op)

    count =
      case tasks do
        [] -> 0
        [[false, open], _] -> length(open)
      end

    %{board | tasks: tasks, open_count: count}
  end

  defp update(sections, %{kind: "add", key: key, value: title}) do
    if find(sections, key) do
      sections
    else
      task = %{
        id: key,
        title: title,
        done: false,
        starred: false,
        assignee: nil,
        due_date: nil,
        due_time: nil,
        note: "",
        subtasks: []
      }

      insert(sections, task)
    end
  end

  defp update(sections, op) do
    id = op.parent || op.id

    case find(sections, id) do
      nil ->
        sections

      task ->
        changed = change(task, op)

        if changed && changed.done == task.done && changed.starred == task.starred do
          Enum.map(sections, fn [flag, rows] ->
            [flag, Enum.map(rows, fn row -> if row.id == id, do: changed, else: row end)]
          end)
        else
          left =
            Enum.map(sections, fn [flag, rows] ->
              [flag, :lists.filter(&(&1.id != id), rows)]
            end)

          cond do
            changed -> insert(left, changed)
            left == [[false, []], [true, []]] -> []
            true -> left
          end
        end
    end
  end

  defp insert([], task), do: insert([[false, []], [true, []]], task)

  defp insert(sections, task) do
    Enum.map(sections, fn [flag, rows] ->
      if flag == task.done do
        if task.starred do
          [flag, [task | rows]]
        else
          stars = :lists.filter(& &1.starred, rows)
          others = :lists.filter(&(!&1.starred), rows)
          [flag, stars ++ [task | others]]
        end
      else
        [flag, rows]
      end
    end)
  end

  defp change(task, %{parent: parent} = op) when not is_nil(parent) do
    child = %{op | parent: nil, kind: if(op.kind == "step", do: "add", else: op.kind)}
    %{task | subtasks: update(task.subtasks, child)}
  end

  defp change(task, %{kind: "set_due_date", value: value}) do
    [date | times] = String.split(value, "T")
    Map.merge(task, %{due_date: if(date != "", do: date), due_time: List.first(times)})
  end

  defp change(task, %{kind: "note", value: note}), do: %{task | note: note}

  defp change(task, %{kind: "assign", value: name}),
    do: %{task | assignee: if(name != "", do: name)}

  defp change(task, %{kind: "done", value: done}), do: %{task | done: done}
  defp change(task, %{kind: "starred", value: starred}), do: %{task | starred: starred}
  defp change(_, %{kind: kind}) when kind in ["delete", "move"], do: nil
end
