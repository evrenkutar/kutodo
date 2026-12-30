defmodule KuToDo.MicrosoftToDo do
  @moduledoc "Import Microsoft To Do exports into the signed-in user's private lists."
  alias KuToDo.{Repo, Tasks}

  @invalid {:error, "Choose valid Microsoft To Do JSON files. No lists were imported."}
  @limit {:error, "Choose up to 50 JSON files, 5 MB total."}

  def import_lists(user_id, json) when is_integer(user_id) and is_binary(json) do
    with true <- byte_size(json) <= 5_000_000,
         {:ok, %{"lists" => [_ | _] = lists}} <- Jason.decode(json),
         true <- length(lists) <= 50,
         {:ok, batch} <- prepare(lists) do
      # Serialize the name and title checks with inserts, even for simultaneous uploads.
      Repo.transact(fn -> save(user_id, batch) end, mode: :immediate)
    else
      false -> @limit
      {:error, message} when is_binary(message) -> {:error, message}
      _ -> @invalid
    end
  end

  def import_lists(_, _), do: @invalid

  defp prepare(lists) do
    batch = Enum.map(lists, &prepare_list/1)
    if :invalid in batch, do: @invalid, else: {:ok, batch}
  end

  defp prepare_list(%{"displayName" => name, "tasks" => tasks}) when is_list(tasks) do
    with {:ok, name} <- Tasks.list_name(name),
         items = Enum.flat_map(tasks, &items/1),
         false <- :invalid in items do
      %{name: name, key: key(name), items: items}
    else
      _ -> :invalid
    end
  end

  defp prepare_list(_), do: :invalid

  @completed ["completed", "done"]
  @statuses @completed ++ ["notstarted", "inprogress", "waitingonothers", "deferred"]

  defp items(%{"status" => status} = task) when is_binary(status) do
    status = String.downcase(String.trim(status))
    steps = Map.get(task, "checklistItems", [])

    if status in @statuses and is_list(steps) do
      case item(task["title"], status in @completed, task["importance"] == "high", nil) do
        :invalid -> [:invalid]
        parent -> [parent | Enum.map(steps, &step(&1, parent.key))]
      end
    else
      [:invalid]
    end
  end

  defp items(_), do: [:invalid]

  defp step(%{"isChecked" => checked, "displayName" => title}, parent) when is_boolean(checked),
    do: item(title, checked, false, parent)

  defp step(_, _), do: :invalid

  defp item(title, done, starred, parent) do
    case Tasks.task_title(title) do
      {:ok, title} ->
        %{title: title, key: key(title), done: done, starred: starred, parent: parent}

      _ ->
        :invalid
    end
  end

  defp key(text) do
    text |> String.normalize(:nfc) |> String.downcase() |> String.split() |> Enum.join(" ")
  end

  defp save(user_id, batch) do
    sql = """
    SELECT id, name FROM lists WHERE owner_id = ?
    AND NOT EXISTS (SELECT 1 FROM memberships WHERE list_id = lists.id)
    """

    private =
      Repo.query!(sql, [user_id]).rows
      |> Enum.group_by(fn [_, name] -> key(name) end, fn [id, _] -> id end)

    stats = %{created: 0, added: 0, done: 0, duplicates: 0, nested: 0, first: nil}
    groups = Enum.group_by(batch, & &1.key)

    batch
    |> Enum.uniq_by(& &1.key)
    |> Enum.reduce_while({:ok, stats}, fn list, {:ok, stats} ->
      matches = Map.get(private, list.key, [])

      case destination(user_id, list.name, matches) do
        {:ok, id} ->
          items = Enum.flat_map(groups[list.key], & &1.items)
          {added, done, nested} = insert_new(user_id, id, items)

          result = %{
            created: stats.created + if(matches == [], do: 1, else: 0),
            added: stats.added + added,
            done: stats.done + done,
            nested: stats.nested + nested,
            duplicates: stats.duplicates + length(items) - added - nested,
            first: stats.first || id
          }

          {:cont, {:ok, result}}

        {:error, _} = error ->
          {:halt, error}
      end
    end)
  end

  defp destination(user_id, name, []), do: Tasks.create_list(user_id, name)
  defp destination(_, _, [id]), do: {:ok, id}

  defp destination(_, name, _) do
    {:error, "Multiple private lists match “#{name}”. Rename one and retry."}
  end

  defp insert_new(user_id, list_id, items) do
    sql = "SELECT id, title, parent_id FROM tasks WHERE list_id = ? ORDER BY id DESC"
    rows = Repo.query!(sql, [list_id]).rows
    nested = restore_steps(list_id, rows, items)
    rows = if nested > 0, do: Repo.query!(sql, [list_id]).rows, else: rows
    ids = Enum.group_by(rows, fn [_, title, parent] -> {parent, key(title)} end, &hd/1)

    # Insert parents first. Within each group, newest IDs display first.
    {roots, steps} =
      Enum.uniq_by(items, &{&1.parent, &1.key}) |> Enum.split_with(&is_nil(&1.parent))

    ordered = Enum.reverse(roots) ++ Enum.reverse(steps)

    {_, added, done} =
      Enum.reduce(ordered, {ids, 0, 0}, fn item, {ids, added, done} = acc ->
        parent = parent_id(ids, item.parent)
        key = {parent, item.key}

        if Map.has_key?(ids, key) do
          acc
        else
          flag = if item.done, do: 1, else: 0

          sql = """
          INSERT INTO tasks (list_id, parent_id, title, done, created_at, done_at)
          VALUES (?1, ?2, ?3, ?4, unixepoch(), CASE WHEN ?4 THEN unixepoch() END) RETURNING id
          """

          [[id]] = Repo.query!(sql, [list_id, parent, item.title, flag]).rows

          if item.starred do
            Repo.query!("INSERT INTO task_stars (task_id, user_id) VALUES (?, ?)", [id, user_id])
          end

          {Map.put(ids, key, [id]), added + 1, done + flag}
        end
      end)

    {added, done, nested}
  end

  defp parent_id(_, nil), do: nil

  defp parent_id(ids, title) do
    case Map.fetch!(ids, {nil, title}) do
      [id] ->
        id

      _ ->
        Repo.rollback("Multiple tasks match a checklist parent. Resolve the duplicate and retry.")
    end
  end

  # The original importer inserted one contiguous, title-deduplicated block per list.
  # Match that block in full before moving any rows. Keep IDs, stars and local edits.
  defp restore_steps(list_id, rows, items) do
    flat = Enum.uniq_by(items, & &1.key)
    roots = MapSet.new(for item <- items, is_nil(item.parent), do: item.key)
    candidates = Enum.reject(flat, &MapSet.member?(roots, &1.key))
    by_title = Map.new(rows, fn [id, title, _] -> {title, id} end)

    with [_ | _] <- candidates,
         true <- Enum.all?(rows, fn [_, _, parent] -> is_nil(parent) end),
         true <- Enum.uniq_by(rows, fn [_, title, _] -> key(title) end) == rows,
         first when is_integer(first) <- by_title[hd(flat).title],
         true <-
           Enum.with_index(flat)
           |> Enum.all?(fn {item, i} -> by_title[item.title] == first - i end) do
      ids = Map.new(flat, &{&1.key, by_title[&1.title]})

      for step <- candidates do
        Repo.query!("UPDATE tasks SET parent_id = ? WHERE list_id = ? AND id = ?", [
          ids[step.parent],
          list_id,
          ids[step.key]
        ])
      end

      length(candidates)
    else
      _ -> 0
    end
  end
end
