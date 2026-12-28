defmodule KuToDo.ListOrder do
  @moduledoc "Personal sidebar ordering, shared by the Hologram client and sync server."

  # Dropping onto a row takes its position. Record the side explicitly so replaying
  # a pending drop against an already updated snapshot can't reverse it.
  def side(lists, id, target) do
    case Enum.find(lists, &(&1.id == id or &1.id == target)) do
      %{id: ^id} -> "after"
      _ -> "before"
    end
  end

  def move(lists, id, target, side) when id != target and side in ["before", "after"] do
    source = Enum.find(lists, &(&1.id == id))
    destination = Enum.find(lists, &(&1.id == target))

    if source && destination && source.starred == destination.starred do
      Enum.flat_map(lists, fn row ->
        cond do
          row.id == id -> []
          row.id != target -> [row]
          side == "before" -> [source, row]
          true -> [row, source]
        end
      end)
    end
  end

  def move(_, _, _, _), do: nil
end
