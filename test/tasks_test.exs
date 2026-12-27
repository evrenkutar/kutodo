defmodule KuToDo.TasksTest do
  use ExUnit.Case

  alias KuToDo.{Accounts, Repo, Tasks}

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    password = Base.encode64(:crypto.strong_rand_bytes(18))
    {:ok, owner} = Accounts.register("Alice", password)
    {:ok, member} = Accounts.register("bob", password)
    %{owner: owner, member: member, password: password, list: Tasks.workspace(owner).active.id}
  end

  test "form submissions create a private list, add a task and share it with a member", ctx do
    alias KuToDoWeb.TasksPage

    form = %{register: true, event: %{"username" => "carol", "password" => ctx.password}}
    server = TasksPage.command(:authenticate, form, %Hologram.Server{})
    assert server.next_action.params.username == "carol"
    server = TasksPage.command(:create_list, %{event: %{"name" => "Dinner"}}, server)
    list = server.next_action.params.board.active
    assert list.name == "Dinner"
    refute list.shared

    task = %{list_id: list.id, event: %{"title" => "Buy rice"}}
    server = TasksPage.command(:add, task, server)
    share = %{list_id: list.id, event: %{"member" => "bob"}}
    TasksPage.command(:share, share, server)
    assert [%{title: "Buy rice"}] = Tasks.workspace(ctx.member, list.id).tasks

    TasksPage.command(:logout, %{}, server)
    TasksPage.command(:add, task, server)
    assert length(Tasks.workspace(ctx.member, list.id).tasks) == 1
  end

  test "account names are unique, login verifies passwords and logout revokes only that session",
       ctx do
    assert {:error, _} = Accounts.register("ALICE", ctx.password)
    assert {:error, _} = Accounts.sign_in("alice", String.reverse(ctx.password))
    assert {:error, _} = Accounts.sign_in("unknown", ctx.password)
    assert {:ok, id} = Accounts.sign_in("Alice", ctx.password)
    assert id == ctx.owner
    first = Accounts.start_session(id)
    second = Accounts.start_session(id)
    refute Accounts.current_user(ctx.member, first)
    assert Accounts.current_user(id, first).username == "alice"
    Accounts.sign_out(first)
    refute Accounts.current_user(id, first)
    assert Accounts.current_user(id, second).username == "alice"
  end

  test "private list data cannot be selected or edited by another user", ctx do
    assert {:ok, _} = Tasks.edit(ctx.owner, ctx.list, {:add, "  Buy tea  "})
    assert [%{id: id, title: "Buy tea"}] = Tasks.workspace(ctx.owner).tasks
    other = Tasks.workspace(ctx.member, ctx.list)
    assert other.tasks == []
    refute Enum.any?(other.lists, &(&1.id == ctx.list))

    for change <- [{:add, "private"}, {:toggle, id}, {:delete, id}, {:share, "bob"}] do
      assert {:error, _} = Tasks.edit(ctx.member, ctx.list, change)
    end
  end

  test "members can edit only the shared list, and only its owner controls membership", ctx do
    {:ok, shared} = Tasks.create_list(ctx.owner, "Trip")
    {:ok, _} = Tasks.edit(ctx.owner, ctx.list, {:add, "Private"})
    [private] = Tasks.workspace(ctx.owner).tasks
    assert {:error, _} = Tasks.edit(ctx.owner, shared, {:share, "alice"})
    assert {:ok, _} = Tasks.edit(ctx.owner, shared, {:share, "Bob"})
    assert Tasks.workspace(ctx.owner, shared).members == ["bob"]
    assert Tasks.workspace(ctx.member, shared).active.shared
    assert {:error, _} = Tasks.edit(ctx.member, shared, {:share, "alice"})
    assert {:error, _} = Tasks.edit(ctx.member, shared, {:revoke, "bob"})
    assert {:error, _} = Tasks.edit(ctx.member, shared, {:delete, private.id})
    assert {:error, _} = Tasks.edit(ctx.member, shared, {:toggle, private.id})
    assert {:ok, _} = Tasks.edit(ctx.member, shared, {:add, "Pack"})
    [task] = Tasks.workspace(ctx.owner, shared).tasks
    assert {:ok, _} = Tasks.edit(ctx.member, shared, {:toggle, task.id})
    assert [%{done: true}] = Tasks.workspace(ctx.owner, shared).tasks
    assert {:ok, _} = Tasks.edit(ctx.owner, shared, {:revoke, "bob"})
    refute Tasks.workspace(ctx.owner, shared).active.shared
    assert Tasks.workspace(ctx.member, shared).active.id != shared
    assert {:error, _} = Tasks.edit(ctx.member, shared, {:delete, task.id})
    assert {:ok, _} = Tasks.edit(ctx.owner, shared, {:delete, task.id})
    assert Tasks.workspace(ctx.owner, shared).tasks == []
  end

  test "invalid names and titles are rejected", ctx do
    for value <- [nil, " \t", String.duplicate("a", 201)] do
      assert {:error, _} = Tasks.create_list(ctx.owner, value)
      assert {:error, _} = Tasks.edit(ctx.owner, ctx.list, {:add, value})
    end
  end
end
