defmodule KuToDo.TaskOrderTest do
  use ExUnit.Case
  alias KuToDo.{Accounts, Repo, Sync, Tasks}

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    {:ok, owner} = Accounts.register("owner", Base.encode64(:crypto.strong_rand_bytes(18)))
    %{user: owner, list: Tasks.workspace(owner).active.id}
  end

  defp op(kind, id, value) do
    %{"key" => Ecto.UUID.generate(), "kind" => kind, "id" => id, "value" => value}
  end

  defp titles(user, list), do: Enum.map(Tasks.workspace(user, list, :sync).tasks, & &1.title)

  test "offline UUID drops survive new tasks and retries after another drop", %{
    user: user,
    list: list
  } do
    [a, b, c] = adds = for title <- ~w(A B C), do: op("add", nil, title)
    first = op("task_order", a["key"], [c["key"], "before"])
    assert [] = Sync.push(user, list, adds ++ [first])
    assert titles(user, list) == ~w(A C B)

    second = op("task_order", a["key"], [b["key"], "after"])
    assert [] = Sync.push(user, list, [second, first, op("add", nil, "D")])
    assert titles(user, list) == ~w(D C B A)
  end

  test "completed starred task order is shared and survives revocation", %{
    user: owner,
    list: list
  } do
    {:ok, guest} = Accounts.register("guest", Base.encode64(:crypto.strong_rand_bytes(18)))
    {:ok, ^list} = Tasks.edit(owner, list, {:share, "guest"})
    for title <- ~w(A B), do: Tasks.edit(owner, list, {:add, title})
    [b, a] = Tasks.workspace(guest, list).tasks

    for task <- [a, b] do
      {:ok, ^list} = Tasks.edit(guest, list, {:done, task.id, true})
      {:ok, ^list} = Tasks.edit(guest, list, {:star_task, task.id})
    end

    move = op("task_order", a.id, [b.id, "before"])
    assert [] = Sync.push(guest, list, [move])
    assert titles(guest, list) == ~w(A B)
    assert titles(owner, list) == ~w(A B)
    assert [] = Sync.push(owner, list, [op("task_order", b.id, [a.id, "before"])])
    assert [] = Sync.push(guest, list, [move])
    assert titles(guest, list) == ~w(B A)
    assert [] = Sync.push(guest, list, [op("task_order", a.id, [b.id, "before"])])
    {:ok, ^list} = Tasks.edit(owner, list, {:revoke, "guest"})
    assert [_] = Sync.push(guest, list, [move])
    {:ok, ^list} = Tasks.edit(owner, list, {:share, "guest"})
    assert titles(guest, list) == ~w(A B)
  end

  test "rejects steps, other lists and changes across completion or star boundaries", %{
    user: user,
    list: list
  } do
    {:ok, other} = Tasks.create_list(user, "Other")
    {:ok, ^other} = Tasks.edit(user, other, {:add, "Other task"})
    [outside] = Tasks.workspace(user, other).tasks
    for title <- ~w(A B C), do: Tasks.edit(user, list, {:add, title})
    [c, b, a] = Tasks.workspace(user, list).tasks
    {:ok, ^list} = Tasks.edit(user, list, {:star_task, b.id})
    {:ok, ^list} = Tasks.edit(user, list, {:done, c.id, true})
    step = op("step", a.id, "Step")
    assert [] = Sync.push(user, list, [step])

    for id <- [a.id, b.id, c.id, outside.id, step["key"], Ecto.UUID.generate()] do
      assert [_] = Sync.push(user, list, [op("task_order", a.id, [id, "before"])])
      assert [_] = Sync.push(user, list, [op("task_order", id, [a.id, "after"])])
    end
  end
end
