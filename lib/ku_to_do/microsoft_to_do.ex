defmodule KuToDo.MicrosoftToDo do
  @moduledoc "Import Microsoft To Do exports into the signed-in user's private lists."
  alias KuToDo.{Repo, Tasks}

  @invalid {:error, "Choose valid Microsoft To Do JSON files. No lists were imported."}
  @limit {:error, "Import up to 50 lists and 2,000 items at a time."}

  def import_lists(user_id, json) when is_integer(user_id) and is_binary(json) do
    with true <- byte_size(json) <= 1_000_000,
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

    cond do
      :invalid in batch -> @invalid
      Enum.sum_by(batch, &length(&1.items)) > 2_000 -> @limit
      true -> {:ok, batch}
    end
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
      parent = item(task["title"], status in @completed, task["importance"] == "high")
      [parent | Enum.map(steps, &step/1)]
    else
      [:invalid]
    end
  end

  defp items(_), do: [:invalid]

  defp step(%{"isChecked" => checked, "displayName" => title}) when is_boolean(checked),
    do: item(title, checked, false)

  defp step(_), do: :invalid

  defp item(title, done, starred) do
    case Tasks.task_title(title) do
      {:ok, title} -> %{title: title, key: key(title), done: done, starred: starred}
      _ -> :invalid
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

    stats = %{created: 0, added: 0, done: 0, duplicates: 0, first: nil}
    groups = Enum.group_by(batch, & &1.key)

    batch
    |> Enum.uniq_by(& &1.key)
    |> Enum.reduce_while({:ok, stats}, fn list, {:ok, stats} ->
      matches = Map.get(private, list.key, [])

      case destination(user_id, list.name, matches) do
        {:ok, id} ->
          items = Enum.flat_map(groups[list.key], & &1.items)
          {added, done} = insert_new(user_id, id, items)

          result = %{
            created: stats.created + if(matches == [], do: 1, else: 0),
            added: stats.added + added,
            done: stats.done + done,
            duplicates: stats.duplicates + length(items) - added,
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
    rows = Repo.query!("SELECT title FROM tasks WHERE list_id = ?", [list_id]).rows
    existing = MapSet.new(rows, fn [title] -> key(title) end)

    new =
      items
      |> Enum.uniq_by(& &1.key)
      |> Enum.reject(&MapSet.member?(existing, &1.key))

    # KuToDo displays newest IDs first. Keep the export's order within each star group.
    for item <- Enum.reverse(new) do
      sql = "INSERT INTO tasks (list_id, title, done) VALUES (?, ?, ?) RETURNING id"
      done = if item.done, do: 1, else: 0
      [[id]] = Repo.query!(sql, [list_id, item.title, done]).rows

      if item.starred do
        Repo.query!("INSERT INTO task_stars (task_id, user_id) VALUES (?, ?)", [id, user_id])
      end
    end

    {length(new), Enum.count(new, & &1.done)}
  end
end
