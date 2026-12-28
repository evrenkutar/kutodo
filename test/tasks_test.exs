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

  test "the old registration request cannot create an account", ctx do
    form = %{register: true, event: %{"username" => "carol", "password" => ctx.password}}
    server = KuToDoWeb.TasksPage.command(:authenticate, form, %Hologram.Server{})

    assert server.next_action.name == :failed
    assert Repo.query!("SELECT id FROM users WHERE username = 'carol'").rows == []
  end

  test "form submissions create a private list, add a task and share it with a member", ctx do
    alias KuToDoWeb.TasksPage

    form = %{event: %{"username" => "alice", "password" => ctx.password}}
    server = TasksPage.command(:authenticate, form, %Hologram.Server{})
    assert server.next_action.params.username == "alice"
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

  test "subtasks are confined to one level and the shared list", ctx do
    %{owner: owner, member: member, list: list} = ctx
    {:ok, _} = Tasks.edit(owner, list, {:add, "Pack"})
    [parent] = Tasks.workspace(owner).tasks
    add = {:add_subtask, parent.id, "Tent"}
    other = Tasks.workspace(member).active.id
    assert {:error, _} = Tasks.edit(member, list, add)
    assert {:error, _} = Tasks.edit(member, other, add)
    {:ok, _} = Tasks.edit(owner, list, {:share, "bob"})
    assert {:ok, ^list} = Tasks.edit(member, list, add)
    assert [%{subtasks: [%{title: "Tent", id: child}]}] = Tasks.workspace(owner).tasks
    assert {:error, _} = Tasks.edit(owner, list, {:add_subtask, child, "Too deep"})
    assert {:ok, _} = Tasks.edit(member, list, {:toggle, child})
    assert [%{done: false, subtasks: [%{done: true}]}] = Tasks.workspace(owner).tasks
    assert {:error, _} = Tasks.edit(owner, list, {:delete, parent.id})
    assert {:ok, _} = Tasks.edit(member, list, {:delete, child})
    assert [%{subtasks: []}] = Tasks.workspace(owner).tasks
    {:ok, _} = Tasks.edit(owner, list, add)
    {:ok, _} = Tasks.edit(owner, list, {:revoke, "bob"})
    assert {:error, _} = Tasks.edit(member, list, {:delete_tree, parent.id})
    assert {:ok, _} = Tasks.edit(owner, list, {:delete_tree, parent.id})
    assert Repo.query!("SELECT id FROM tasks WHERE list_id = ?", [list]).rows == []
  end

  test "only the owner can rename or remove a shared list", ctx do
    %{owner: owner, member: member, list: list} = ctx
    assert {:ok, ^list} = Tasks.edit(owner, list, {:add, "Pack"})
    assert {:ok, ^list} = Tasks.edit(owner, list, {:share, "bob"})
    assert {:error, _} = Tasks.edit(member, list, {:rename, "Trip"})
    assert {:error, _} = Tasks.edit(member, list, :remove_list)
    assert {:error, _} = Tasks.edit(owner, list, {:rename, "  "})
    assert {:ok, ^list} = Tasks.edit(owner, list, {:rename, " Trip "})
    shared = Tasks.workspace(member, list)
    assert shared.active.name == "Trip"
    assert [%{title: "Pack"}] = shared.tasks

    assert {:ok, nil} = Tasks.edit(owner, list, :remove_list)
    assert Tasks.workspace(member, list).active.id != list
    assert Repo.query!("SELECT id FROM tasks WHERE list_id = ?", [list]).rows == []
    assert Repo.query!("SELECT user_id FROM memberships WHERE list_id = ?", [list]).rows == []
  end

  test "removal requires confirmation and the last list can be replaced", ctx do
    alias KuToDoWeb.TasksPage

    form = %{event: %{"username" => "alice", "password" => ctx.password}}
    server = TasksPage.command(:authenticate, form, %Hologram.Server{})
    params = %{list_id: ctx.list}
    server = TasksPage.command(:remove_list, params, server)
    assert server.next_action.params.board.active.id == ctx.list
    server = TasksPage.command(:remove_list, Map.put(params, :confirmed, true), server)
    assert %{active: nil, lists: [], tasks: []} = server.next_action.params.board
    server = TasksPage.command(:create_list, %{event: %{"name" => "Next"}}, server)
    assert server.next_action.params.board.active.name == "Next"
  end

  test "newest pins come first, ahead of stars, until unpinned", %{owner: owner, list: first} do
    {:ok, second} = Tasks.create_list(owner, "Second")
    {:ok, third} = Tasks.create_list(owner, "Third")
    {:ok, _} = Tasks.edit(owner, second, :star_list)
    order = fn -> Enum.map(Tasks.workspace(owner).lists, & &1.id) end

    assert {:ok, ^third} = Tasks.edit(owner, third, {:pin_list, true})
    assert order.() == [third, second, first]
    assert {:ok, ^first} = Tasks.edit(owner, first, {:pin_list, true})
    assert order.() == [first, third, second]
    assert {:ok, ^third} = Tasks.edit(owner, third, {:pin_list, false})
    assert order.() == [first, second, third]
    assert {:ok, ^first} = Tasks.edit(owner, first, {:pin_list, false})
    assert order.() == [second, first, third]
  end

  test "members' pins are personal and cleared when access ends", ctx do
    %{owner: owner, member: member, list: list} = ctx
    assert {:error, _} = Tasks.edit(member, list, {:pin_list, true})
    {:ok, _} = Tasks.edit(owner, list, {:share, "bob"})
    assert {:ok, ^list} = Tasks.edit(member, list, {:pin_list, true})
    assert [%{id: ^list, pinned: true}, _] = Tasks.workspace(member).lists
    refute Tasks.workspace(owner).active.pinned

    {:ok, _} = Tasks.edit(owner, list, {:revoke, "bob"})
    assert {:error, _} = Tasks.edit(member, list, {:pin_list, true})
    {:ok, _} = Tasks.edit(owner, list, {:share, "bob"})
    refute Tasks.workspace(member, list).active.pinned
  end

  test "stars sort lists and tasks for the current user only", %{owner: owner, member: member} do
    {:ok, list} = Tasks.create_list(owner, "Weekend")
    {:ok, _} = Tasks.edit(owner, list, {:share, "bob"})
    {:ok, _} = Tasks.edit(owner, list, {:add, "First"})
    {:ok, _} = Tasks.edit(owner, list, {:add, "Second"})
    [_, first] = Tasks.workspace(member, list).tasks
    assert {:ok, ^list} = Tasks.edit(member, list, :star_list)
    assert {:ok, ^list} = Tasks.edit(member, list, {:star_task, first.id})
    board = Tasks.workspace(member)
    assert [%{id: ^list, starred: true}, _] = board.lists
    assert [%{title: "First", starred: true}, %{starred: false}] = board.tasks
    owner_board = Tasks.workspace(owner, list)
    refute owner_board.active.starred
    assert [%{title: "Second"}, %{starred: false}] = owner_board.tasks
    assert {:ok, ^list} = Tasks.edit(member, list, :star_list)
    assert {:ok, ^list} = Tasks.edit(member, list, {:star_task, first.id})
    assert Tasks.workspace(member, list).tasks == owner_board.tasks
    refute Tasks.workspace(member, list).active.starred
  end

  test "only owners can clear completed items and open steps survive", ctx do
    %{owner: owner, member: member, list: list} = ctx
    {:ok, _} = Tasks.edit(owner, list, {:share, "bob"})
    {:ok, other} = Tasks.create_list(owner, "Other")
    {:ok, _} = Tasks.edit(owner, other, {:add, "Keep"})
    [keep] = Tasks.workspace(owner, other).tasks
    {:ok, _} = Tasks.edit(owner, other, {:toggle, keep.id})

    {:ok, _} = Tasks.edit(owner, list, {:add, "Open"})
    {:ok, _} = Tasks.edit(owner, list, {:add, "Finished"})
    [finished, open] = Tasks.workspace(owner, list).tasks
    {:ok, _} = Tasks.edit(owner, list, {:add_subtask, finished.id, "Promote"})
    {:ok, _} = Tasks.edit(owner, list, {:add_subtask, open.id, "Checked"})
    {:ok, _} = Tasks.edit(owner, list, {:add_subtask, open.id, "Nested"})
    [%{subtasks: [promote]}, %{subtasks: [nested, checked]}] = Tasks.workspace(owner, list).tasks
    {:ok, _} = Tasks.edit(member, list, {:toggle, checked.id})
    {:ok, _} = Tasks.edit(member, list, {:toggle, finished.id})

    assert {:error, _} = Tasks.edit(member, list, :clear_completed)
    assert {:ok, ^list} = Tasks.edit(owner, list, :clear_completed)

    assert Tasks.workspace(member, list).tasks == [
             Map.put(promote, :subtasks, []),
             %{open | subtasks: [nested]}
           ]

    assert [%{done: true}] = Tasks.workspace(owner, other).tasks
  end

  test "only owners set a list's shared icon", %{owner: owner, member: member, list: list} do
    {:ok, _} = Tasks.edit(owner, list, {:share, "bob"})
    assert {:error, _} = Tasks.edit(member, list, {:icon, "🏠"})
    assert {:error, _} = Tasks.edit(owner, list, {:icon, "not an icon"})
    assert {:ok, ^list} = Tasks.edit(owner, list, {:icon, "🏠"})
    assert Tasks.workspace(member, list).active.icon == "🏠"
    assert {:ok, ^list} = Tasks.edit(owner, list, {:icon, ""})
    assert Tasks.workspace(member, list).active.icon == ""
  end

  test "assignments are restricted to this list's current members", ctx do
    %{owner: owner, member: member, list: list} = ctx
    {:ok, carol} = Accounts.register("carol", ctx.password)
    {:ok, _} = Tasks.edit(owner, list, {:add, "Pack"})
    [%{id: task}] = Tasks.workspace(owner).tasks
    assert {:error, _} = Tasks.edit(owner, list, {:assign, task, "bob"})
    {:ok, _} = Tasks.edit(owner, list, {:share, "bob"})
    {:ok, other} = Tasks.create_list(owner, "Other")
    {:ok, _} = Tasks.edit(owner, other, {:share, "carol"})
    assert {:error, _} = Tasks.edit(carol, list, {:assign, task, "bob"})
    assert {:error, _} = Tasks.edit(owner, other, {:assign, task, "carol"})
    assert {:error, _} = Tasks.edit(owner, other, {:star_task, task})
    assert {:error, _} = Tasks.edit(member, list, {:assign, task, "carol"})
    {:ok, _} = Tasks.edit(owner, list, {:share, "carol"})
    assert {:ok, ^list} = Tasks.edit(member, list, {:assign, task, "carol"})
    assert [%{assignee: "carol"}] = Tasks.workspace(owner, list).tasks
    assert {:ok, ^list} = Tasks.edit(owner, list, {:assign, task, ""})
    assert [%{assignee: nil}] = Tasks.workspace(member, list).tasks
    {:ok, _} = Tasks.edit(owner, list, {:assign, task, "bob"})
    {:ok, _} = Tasks.edit(member, list, {:star_task, task})
    {:ok, _} = Tasks.edit(member, list, :star_list)
    {:ok, _} = Tasks.edit(owner, list, {:revoke, "bob"})
    assert {:error, _} = Tasks.edit(owner, list, {:assign, task, "bob"})
    assert {:error, _} = Tasks.edit(member, list, :star_list)
    assert Tasks.workspace(carol, list).members == ["carol"]
    {:ok, _} = Tasks.edit(owner, list, {:share, "bob"})

    assert %{active: %{starred: false}, tasks: [%{assignee: nil, starred: false}]} =
             Tasks.workspace(member, list)
  end

  test "pictures are scoped to the signed-in user and current collaborators", ctx do
    alias KuToDo.ProfilePictures
    alias KuToDoWeb.TasksPage

    login = %{event: %{"username" => "bob", "password" => ctx.password}}
    server = TasksPage.command(:authenticate, login, %Hologram.Server{})
    pixels = Base.encode64(:binary.copy(<<12, 45, 78, 255>>, 96 * 96))
    params = %{user_id: ctx.owner, event: %{"pixels" => pixels}}
    saved = TasksPage.command(:save_picture, params, server)
    key = saved.next_action.params.picture
    assert <<137, "PNG", _::binary>> = ProfilePictures.fetch(ctx.member, key)
    refute ProfilePictures.fetch(ctx.owner, key)
    {:ok, _} = Tasks.edit(ctx.owner, ctx.list, {:share, "bob"})
    assert %{"bob" => ^key} = Tasks.workspace(ctx.owner).pictures
    assert ProfilePictures.fetch(ctx.owner, key)
    {:ok, _} = Tasks.edit(ctx.owner, ctx.list, {:revoke, "bob"})
    refute ProfilePictures.fetch(ctx.owner, key)
    {:ok, replacement} = ProfilePictures.save(ctx.member, pixels)
    refute ProfilePictures.fetch(ctx.member, key)
    TasksPage.command(:logout, %{}, server)
    TasksPage.command(:remove_picture, %{}, server)
    assert ProfilePictures.fetch(ctx.member, replacement)
    ProfilePictures.remove(ctx.member)
    refute ProfilePictures.fetch(ctx.member, replacement)
  end

  test "pictures require a complete square of pixels", ctx do
    for invalid <- [nil, "", "abc", String.duplicate("!", 49_152), String.duplicate("A", 49_156)] do
      assert {:error, _} = KuToDo.ProfilePictures.save(ctx.member, invalid)
    end
  end

  test "invalid names and titles are rejected", ctx do
    for value <- [nil, " \t", String.duplicate("a", 201)] do
      assert {:error, _} = Tasks.create_list(ctx.owner, value)
      assert {:error, _} = Tasks.edit(ctx.owner, ctx.list, {:add, value})
    end
  end
end
