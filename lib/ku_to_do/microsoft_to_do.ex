defmodule KuToDo.MicrosoftToDo do
  @moduledoc "Import Microsoft To Do exports into the signed-in user's private lists."
  alias KuToDo.{Repo, Tasks}

  @invalid {:error, "Choose valid Microsoft To Do JSON files. No lists were imported."}
  @limit {:error, "Import up to 50 lists and 2,000 items at a time."}

  def import_lists(user_id, json, include_steps)
      when is_integer(user_id) and is_binary(json) and is_boolean(include_steps) do
    with true <- byte_size(json) <= 1_000_000,
         {:ok, %{"lists" => [_ | _] = lists}} <- Jason.decode(json),
         true <- length(lists) <= 50,
         {:ok, batch} <- prepare(lists, include_steps) do
      # Serialize the name and title checks with inserts, even for simultaneous uploads.
      Repo.transact(fn -> save(user_id, batch) end, mode: :immediate)
    else
      false -> @limit
      {:error, message} when is_binary(message) -> {:error, message}
      _ -> @invalid
    end
  end

  def import_lists(_, _, _), do: @invalid

  defp prepare(lists, include_steps) do
    batch = Enum.map(lists, &prepare_list(&1, include_steps))

    cond do
      :invalid in batch -> @invalid
      Enum.sum_by(batch, &length(&1.items)) > 2_000 -> @limit
      true -> {:ok, batch}
    end
  end

  defp prepare_list(%{"displayName" => name, "tasks" => tasks}, include_steps)
       when is_list(tasks) do
    with {:ok, name} <- Tasks.list_name(name),
         items = Enum.flat_map(tasks, &items(&1, include_steps)),
         false <- :invalid in items do
      %{name: name, key: key(name), items: items}
    else
      _ -> :invalid
    end
  end

  defp prepare_list(_, _), do: :invalid

  defp items(%{"status" => status} = task, include_steps) when is_binary(status) do
    steps = if include_steps, do: Map.get(task, "checklistItems", []), else: []

    case String.downcase(String.trim(status)) do
      completed when completed in ["completed", "done"] ->
        [:done]

      open
      when open in ["notstarted", "inprogress", "waitingonothers", "deferred"] and
             is_list(steps) ->
        [item(task["title"], task["importance"] == "high") | Enum.map(steps, &step/1)]

      _ ->
        [:invalid]
    end
  end

  defp items(_, _), do: [:invalid]
  defp step(%{"isChecked" => true}), do: :done
  defp step(%{"isChecked" => false, "displayName" => title}), do: item(title, false)
  defp step(_), do: :invalid

  defp item(title, starred) do
    case Tasks.task_title(title) do
      {:ok, title} -> %{title: title, key: key(title), starred: starred}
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
          {done, open} = Enum.split_with(items, &(&1 == :done))
          added = insert_new(user_id, id, open)

          result = %{
            created: stats.created + if(matches == [], do: 1, else: 0),
            added: stats.added + added,
            done: stats.done + length(done),
            duplicates: stats.duplicates + length(open) - added,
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

  defp insert_new(user_id, list_id, open) do
    rows = Repo.query!("SELECT title FROM tasks WHERE list_id = ?", [list_id]).rows
    existing = MapSet.new(rows, fn [title] -> key(title) end)

    new =
      open
      |> Enum.uniq_by(& &1.key)
      |> Enum.reject(&MapSet.member?(existing, &1.key))

    # KuToDo displays newest IDs first. Keep the export's order within each star group.
    for item <- Enum.reverse(new) do
      sql = "INSERT INTO tasks (list_id, title) VALUES (?, ?) RETURNING id"
      [[id]] = Repo.query!(sql, [list_id, item.title]).rows

      if item.starred do
        Repo.query!("INSERT INTO task_stars (task_id, user_id) VALUES (?, ?)", [id, user_id])
      end
    end

    length(new)
  end
end
