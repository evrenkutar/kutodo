defmodule KuToDoWeb.DueDateTest do
  use ExUnit.Case, async: true

  alias KuToDoWeb.{DueDate, LocalTasks}

  test "only unfinished tasks before the viewer's current day are overdue" do
    task = %{done: false, due_date: "2028-02-29"}
    refute DueDate.overdue?(task, "")
    refute DueDate.overdue?(task, "2028-02-28")
    refute DueDate.overdue?(task, "2028-02-29")
    assert DueDate.overdue?(task, "2028-03-01")
    refute DueDate.overdue?(%{task | done: true}, "2028-03-01")
    refute DueDate.overdue?(%{done: false}, "2028-03-01")
  end

  test "replaying offline dates handles old snapshots, pending subtasks and clearing" do
    task = %{id: 1, done: false, starred: false, subtasks: []}
    snapshot = %{tasks: [[false, [task]], [true, []]], open_count: 1}
    date = %{kind: "set_due_date", id: 1, parent: nil, value: "2028-02-29"}
    step = %{kind: "step", id: 1, parent: 1, key: "local", value: "Pack"}
    child_date = %{date | id: "local", parent: 1, value: "2028-02-29T08:45"}
    timed = Enum.reduce([step, child_date], snapshot, &LocalTasks.replay/2)
    child = LocalTasks.find(LocalTasks.find(timed.tasks, 1).subtasks, "local")
    assert child.due_time == "08:45"
    refute DueDate.overdue?(child, "2028-02-29T08:45")
    assert DueDate.overdue?(child, "2028-02-29T08:46")
    ops = [date, step, child_date, %{date | value: ""}, %{child_date | value: "2028-03-01"}]
    board = Enum.reduce(ops, snapshot, &LocalTasks.replay/2)
    parent = LocalTasks.find(board.tasks, 1)
    assert parent.due_date == nil
    assert LocalTasks.find(parent.subtasks, "local").due_date == "2028-03-01"
    assert LocalTasks.find(parent.subtasks, "local").due_time == nil
    assert Enum.reduce(ops, board, &LocalTasks.replay/2) == board
  end
end
