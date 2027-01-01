defmodule KuToDo.SyncTest do
  use ExUnit.Case
  alias KuToDo.{Accounts, Repo, Sync, Tasks}
  alias KuToDoWeb.{Endpoint, LocalTasks, TasksPage}

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    {:ok, user} = Accounts.register("owner", Base.encode64(:crypto.strong_rand_bytes(18)))
    %{user: user, list: Tasks.workspace(user).active.id}
  end

  defp op(kind, id, value) do
    %{"key" => Ecto.UUID.generate(), "kind" => kind, "id" => id, "value" => value}
  end

  test "offline task times survive retries and reopening clears completion", ctx do
    add = Map.put(op("add", nil, "Groceries"), "occurred_at", 1_700_000_000)
    step = Map.put(op("step", add["key"], "Milk"), "occurred_at", 1_700_000_010)
    done = Map.put(op("done", step["key"], true), "occurred_at", 1_700_000_020)
    edits = [add, step, done]
    assert [] = Sync.push(ctx.user, ctx.list, edits)
    assert [] = Sync.push(ctx.user, ctx.list, edits ++ [op("done", step["key"], true)])
    [task] = Tasks.workspace(ctx.user, ctx.list, :all).tasks
    assert task.created_at == 1_700_000_000
    assert [%{created_at: 1_700_000_010, done_at: 1_700_000_020}] = task.subtasks
    assert [] = Sync.push(ctx.user, ctx.list, [op("done", step["key"], false)])
    assert [%{subtasks: [%{done_at: nil}]}] = Tasks.workspace(ctx.user, ctx.list, :all).tasks
  end

  test "sidebar order survives replay, new lists and selection changes", %{user: user, list: a} do
    {:ok, b} = Tasks.create_list(user, "B")
    {:ok, c} = Tasks.create_list(user, "C")
    board = TasksPage.load_board(user, b)
    side = KuToDo.ListOrder.side(board.lists, c, a)
    edit = %{kind: "list_order", id: c, value: [a, side]}
    moved = LocalTasks.replay(edit, board)
    assert Enum.map(moved.lists, & &1.id) == [c, a, b]
    assert LocalTasks.replay(edit, moved) == moved
    first = op("list_order", c, [a, side])
    assert [] = Sync.push(user, b, [first])
    assert TasksPage.load_board(user, b) == moved

    assert [] = Sync.push(user, a, [op("list_order", c, [b, "after"]), first])
    {:ok, d} = Tasks.create_list(user, "D")
    assert Enum.map(Tasks.workspace(user).lists, & &1.id) == [a, b, c, d]
  end

  test "only accessible lists in the same star group move for all members", ctx do
    {:ok, other} = Accounts.register("guest", Base.encode64(:crypto.strong_rand_bytes(18)))
    {:ok, b} = Tasks.create_list(ctx.user, "B")
    {:ok, c} = Tasks.create_list(ctx.user, "C")

    for id <- [b, c] do
      {:ok, ^id} = Tasks.edit(ctx.user, id, {:share, "guest"})
      {:ok, ^id} = Tasks.edit(other, id, :star_list)
    end

    own = Tasks.workspace(other).lists |> List.last() |> Map.fetch!(:id)
    move = op("list_order", c, [b, "before"])
    assert [] = Sync.push(other, own, [move])
    assert Enum.map(Tasks.workspace(other).lists, & &1.id) == [c, b, own]
    assert Enum.map(Tasks.workspace(ctx.user).lists, & &1.id) == [c, b, ctx.list]
    {:ok, ^b} = Tasks.edit(ctx.user, b, {:revoke, "guest"})

    assert [_, _, _] =
             Sync.push(other, own, [
               op("list_order", c, [own, "before"]),
               op("list_order", b, [c, "before"]),
               op("list_order", c, [b, "after"])
             ])

    assert Enum.map(Tasks.workspace(other).lists, & &1.id) == [c, own]
    assert Enum.map(Tasks.workspace(ctx.user).lists, & &1.id) == [c, b, ctx.list]
  end

  test "sidebar moves preserve the relative order of hidden and untouched lists", ctx do
    {:ok, other} = Accounts.register("guest", Base.encode64(:crypto.strong_rand_bytes(18)))
    own = Tasks.workspace(other).active.id
    {:ok, b} = Tasks.create_list(ctx.user, "B")
    {:ok, hidden} = Tasks.create_list(ctx.user, "Private")
    {:ok, c} = Tasks.create_list(ctx.user, "C")
    for id <- [b, c], do: Tasks.edit(ctx.user, id, {:share, "guest"})

    assert [] = Sync.push(other, own, [op("list_order", b, [c, "after"])])
    assert Enum.map(Tasks.visible_lists(other), & &1.id) == [own, c, b]
    assert Enum.map(Tasks.visible_lists(ctx.user), & &1.id) == [ctx.list, hidden, c, b]
    assert [] = Sync.push(ctx.user, c, [op("list_order", b, [hidden, "before"])])
    assert Enum.map(Tasks.visible_lists(other), & &1.id) == [own, b, c]
    assert Enum.map(Tasks.visible_lists(ctx.user), & &1.id) == [ctx.list, b, hidden, c]
  end

  test "open and completed pages are independent and clamp when the last row moves" do
    sections = [[false, Enum.to_list(1..81)], [true, Enum.to_list(1..42)]]
    positions = %{false => 3, true => 2}

    assert [[false, [81], 81, 3, 3], [true, [41, 42], 42, 2, 2]] =
             LocalTasks.pages(sections, positions)

    assert [[false, page, 80, 2, 2], [true, [], 0, 1, 1]] =
             LocalTasks.pages([[false, Enum.to_list(1..80)], [true, []]], positions)

    assert page == Enum.to_list(41..80)
  end

  test "recovering a lost response preserves dependent edits and never replays a toggle", ctx do
    parent = op("add", nil, "Travel")
    id = parent["key"]
    step = op("step", id, "Ticket")

    edits = [
      parent,
      step,
      op("done", step["key"], true),
      op("starred", id, true),
      Map.put(op("note", id, "Bus"), "base", "")
    ]

    assert [] = Sync.push(ctx.user, ctx.list, edits)
    assert [] = Sync.push(ctx.user, ctx.list, edits)

    assert [%{id: ^id, note: "Bus", starred: true, subtasks: [%{done: true}]}] =
             Tasks.workspace(ctx.user, ctx.list, :sync).tasks

    assert [] =
             Sync.push(ctx.user, ctx.list, [
               op("starred", id, false),
               op("done", step["key"], false)
             ])

    assert [] = Sync.push(ctx.user, ctx.list, edits)
    assert [%{starred: false, subtasks: [%{done: false}]}] = Tasks.workspace(ctx.user).tasks
    assert [] = Sync.push(ctx.user, ctx.list, [op("delete", id, [step["key"]])])
    assert [] = Sync.push(ctx.user, ctx.list, edits)
    assert [] = Tasks.workspace(ctx.user).tasks
  end

  test "a conflicting note and a newly added step survive offline writes", ctx do
    Tasks.edit(ctx.user, ctx.list, {:add, "Shared"})
    [task] = Tasks.workspace(ctx.user).tasks
    Tasks.edit(ctx.user, ctx.list, {:save_note, task.id, "Changed"})
    Tasks.edit(ctx.user, ctx.list, {:add_subtask, task.id, "New"})

    changes = [
      Map.put(op("note", task.id, "My draft"), "base", ""),
      op("delete", task.id, []),
      op("done", task.id, true)
    ]

    assert [_, _] = Sync.push(ctx.user, ctx.list, changes)

    assert [%{done: true, note: "Changed", subtasks: [%{title: "New"}]}] =
             Tasks.workspace(ctx.user).tasks
  end

  test "a member cannot write after revocation or reference another creator's local id", ctx do
    {:ok, member} = Accounts.register("member", Base.encode64(:crypto.strong_rand_bytes(18)))
    Tasks.edit(ctx.user, ctx.list, {:share, "member"})
    task = op("add", nil, "Private key")
    assert [] = Sync.push(ctx.user, ctx.list, [task])
    assert [_] = Sync.push(member, ctx.list, [op("done", task["key"], true)])
    Tasks.edit(ctx.user, ctx.list, {:revoke, "member"})
    assert [_] = Sync.push(member, ctx.list, [op("add", nil, "Stale")])
    assert [%{done: false}] = Tasks.workspace(ctx.user).tasks
  end

  test "shared dates reject invalid, wrong-list and revoked edits", ctx do
    {:ok, member} = Accounts.register("member", Base.encode64(:crypto.strong_rand_bytes(18)))
    Tasks.edit(ctx.user, ctx.list, {:share, "member"})
    Tasks.edit(ctx.user, ctx.list, {:add, "Book"})
    [%{id: id, due_date: nil, due_time: nil}] = Tasks.workspace(member, ctx.list).tasks
    assert [] = Sync.push(member, ctx.list, [op("set_due_date", id, "2028-02-29T15:20")])

    for value <- [
          nil,
          true,
          "2027-02-29",
          "0000-01-01",
          "2028-3-1",
          "2028-02-29T12:00:00Z",
          "2028-02-29T24:00",
          "2028-02-29T00:60",
          "2028-02-29T9:00",
          "2027-02-29T09:00",
          "09:00"
        ] do
      assert [_] = Sync.push(member, ctx.list, [op("set_due_date", id, value)])
    end

    {:ok, other} = Tasks.create_list(member, "Other")
    clear = op("set_due_date", id, "")
    assert [_] = Sync.push(member, other, [clear])
    Tasks.edit(ctx.user, ctx.list, {:revoke, "member"})
    assert [_] = Sync.push(member, ctx.list, [clear])

    assert [%{due_date: "2028-02-29", due_time: "15:20"}] =
             Tasks.workspace(ctx.user, ctx.list).tasks
  end

  test "clone and move include the checklist, resolve local ids and tolerate retries", ctx do
    {:ok, target} = Tasks.create_list(ctx.user, "Second")
    task = op("add", nil, "Trip")
    id = task["key"]
    step = op("step", id, "Tickets")
    base = ["Bus", [step["key"]]]
    clone = Map.put(op("clone", id, target), "base", base)
    move = Map.put(op("move", id, target), "base", base)

    edits = [
      task,
      step,
      op("set_due_date", id, "2028-03-01T00:00"),
      op("set_due_date", step["key"], "2028-02-29T23:59"),
      op("done", step["key"], true),
      op("done", id, true),
      op("starred", id, true),
      Map.put(op("note", id, "Bus"), "base", ""),
      clone
    ]

    assert [] = Sync.push(ctx.user, ctx.list, edits)
    assert [] = Sync.push(ctx.user, ctx.list, edits)
    [original] = Tasks.workspace(ctx.user, ctx.list).tasks
    [copy] = Tasks.workspace(ctx.user, target).tasks

    assert %{
             title: "Trip",
             note: "Bus",
             done: true,
             due_date: "2028-03-01",
             due_time: "00:00",
             subtasks: [
               %{title: "Tickets", done: true, due_date: "2028-02-29", due_time: "23:59"}
             ]
           } = copy

    refute copy.id == original.id
    refute hd(copy.subtasks).id == hd(original.subtasks).id
    Tasks.edit(ctx.user, target, {:save_note, copy.id, "Train"})

    assert [] = Sync.push(ctx.user, ctx.list, [move, move])
    assert [] = Tasks.workspace(ctx.user, ctx.list).tasks
    assert [^original, %{note: "Train"}] = Tasks.workspace(ctx.user, target).tasks
    assert [%{id: ^id}, _] = Tasks.workspace(ctx.user, target, :sync).tasks
  end

  test "transfers require current access to both lists and a top-level task", ctx do
    {:ok, member} = Accounts.register("member", Base.encode64(:crypto.strong_rand_bytes(18)))
    target = Tasks.workspace(member).active.id
    Tasks.edit(ctx.user, ctx.list, {:add, "Trip"})
    [task] = Tasks.workspace(ctx.user).tasks
    Tasks.edit(ctx.user, ctx.list, {:add_subtask, task.id, "Ticket"})
    [%{subtasks: [step]}] = Tasks.workspace(ctx.user).tasks

    for kind <- [:move, :clone] do
      assert {:error, _} = Tasks.edit(ctx.user, ctx.list, {kind, task.id, target})
      assert {:error, _} = Tasks.edit(member, ctx.list, {kind, task.id, target})
      assert {:error, _} = Tasks.edit(ctx.user, ctx.list, {kind, task.id, ctx.list})
    end

    Tasks.edit(ctx.user, ctx.list, {:share, "member"})
    Tasks.edit(ctx.user, ctx.list, {:assign, task.id, "owner"})
    Tasks.edit(ctx.user, ctx.list, {:star_task, task.id})
    assert {:error, _} = Tasks.edit(member, ctx.list, {:move, step.id, target})
    assert {:error, _} = Tasks.edit(member, target, {:clone, task.id, ctx.list})
    assert {:ok, _} = Tasks.edit(member, ctx.list, {:move, task.id, target})
    assert [%{assignee: nil, subtasks: [^step]}] = Tasks.workspace(member, target).tasks
    Tasks.edit(member, target, {:share, "owner"})
    assert [%{starred: true}] = Tasks.workspace(ctx.user, target).tasks
    Tasks.edit(member, target, {:assign, task.id, "member"})
    assert {:ok, _} = Tasks.edit(ctx.user, target, {:clone, task.id, ctx.list})
    assert [%{assignee: "member", starred: false}] = Tasks.workspace(ctx.user, ctx.list).tasks
  end

  test "pending transfers reject unseen notes and new subtasks", ctx do
    {:ok, target} = Tasks.create_list(ctx.user, "Second")
    Tasks.edit(ctx.user, ctx.list, {:add, "Trip"})
    [task] = Tasks.workspace(ctx.user).tasks
    Tasks.edit(ctx.user, ctx.list, {:save_note, task.id, "Changed"})
    clone = Map.put(op("clone", task.id, target), "base", ["", []])
    assert [_] = Sync.push(ctx.user, ctx.list, [clone])
    Tasks.edit(ctx.user, ctx.list, {:add_subtask, task.id, "New"})
    move = Map.put(op("move", task.id, target), "base", ["Changed", []])
    assert [_] = Sync.push(ctx.user, ctx.list, [move])
    assert [] = Tasks.workspace(ctx.user, target).tasks
    assert [%{note: "Changed", subtasks: [_]}] = Tasks.workspace(ctx.user, ctx.list).tasks
  end

  test "sync requires a live session, matching identity and custom request header", ctx do
    token = Accounts.start_session(ctx.user)

    call = fn username, headers ->
      body =
        Jason.encode!(%{
          username: username,
          list: ctx.list,
          operations: [op("add", nil, "Saved")]
        })

      conn =
        Plug.Test.conn(:post, "/sync", body)
        |> Plug.Conn.put_req_header("content-type", "application/json")
        |> Plug.Test.init_test_session(%{token: token, hologram_user_id: ctx.user})

      conn = if headers, do: Plug.Conn.put_req_header(conn, "x-kutodo-sync", "1"), else: conn
      Endpoint.call(conn, Endpoint.init([])).status
    end

    assert call.("owner", false) == 400
    assert call.("other", true) == 401
    assert call.("owner", true) == 200
    Accounts.sign_out(token)
    assert call.("owner", true) == 401
    assert [%{title: "Saved"}] = Tasks.workspace(ctx.user).tasks
  end

  test "project a pending creation only once over a refreshed list", ctx do
    task = op("add", nil, "Plan")
    [] = Sync.push(ctx.user, ctx.list, [task])
    board = TasksPage.load_board(ctx.user, ctx.list)
    add = %{kind: "add", value: "Plan", key: task["key"]}
    assert board == LocalTasks.replay(add, board)
    done = LocalTasks.replay(%{kind: "done", id: task["key"], parent: nil, value: true}, board)
    assert done.open_count == 0
    assert LocalTasks.find(done.tasks, task["key"]).done
  end
end
