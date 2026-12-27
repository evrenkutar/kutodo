defmodule KuToDo.MicrosoftToDoTest do
  use ExUnit.Case

  alias KuToDo.{Accounts, MicrosoftToDo, Repo, Tasks}
  alias KuToDoWeb.TasksPage

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    password = Base.encode64(:crypto.strong_rand_bytes(18))
    {:ok, user} = Accounts.register("alice", password)
    %{user: user, password: password}
  end

  defp list(name, tasks), do: %{displayName: name, tasks: tasks}
  defp task(title), do: %{title: title, status: "notStarted"}
  defp export(lists), do: Jason.encode!(%{lists: lists})

  test "only open tasks and unchecked steps of open tasks are imported", %{user: user} do
    steps = [%{displayName: "Boots", isChecked: false}, %{displayName: "Map", isChecked: true}]

    tasks = [
      %{title: "Pack", status: "inProgress", checklistItems: steps},
      %{
        title: "Finished",
        status: "done",
        checklistItems: [%{displayName: "Old", isChecked: false}]
      },
      %{title: "Closed", status: "completed"},
      %{title: "Tickets", status: "notStarted", importance: "high"}
    ]

    json = export([list("Trip", tasks)])

    assert {:ok, %{first: id, added: 3, done: 3, duplicates: 0}} =
             MicrosoftToDo.import_lists(user, json, true)

    assert [
             %{title: "Tickets", starred: true},
             %{title: "Pack", done: false},
             %{title: "Boots", done: false}
           ] = Tasks.workspace(user, id).tasks

    assert {:ok, %{added: 2}} =
             MicrosoftToDo.import_lists(user, export([list("Work", tasks)]), false)
  end

  test "duplicates are scoped to a list across files, repeated imports and existing completed tasks",
       %{user: user} do
    id = Tasks.workspace(user).active.id
    {:ok, _} = Tasks.edit(user, id, {:add, "Buy milk"})
    [milk] = Tasks.workspace(user).tasks
    {:ok, _} = Tasks.edit(user, id, {:toggle, milk.id})

    json =
      export([
        list("My tasks", [task(" buy  MILK "), task("Café"), task("Cafe\u0301")]),
        list("MY TASKS", [task("CAFÉ"), task("Bread")]),
        list("Office", [task("Bread")])
      ])

    assert {:ok, %{created: 1, added: 3, duplicates: 3}} =
             MicrosoftToDo.import_lists(user, json, true)

    assert {:ok, %{created: 0, added: 0, duplicates: 6}} =
             MicrosoftToDo.import_lists(user, json, true)

    assert [%{title: "Café"}, %{title: "Bread"}, %{title: "Buy milk", done: true}] =
             Tasks.workspace(user).tasks
  end

  test "a matching shared list is never an import destination", ctx do
    {:ok, other} = Accounts.register("bob", ctx.password)
    shared = Tasks.workspace(other).active.id
    {:ok, _} = Tasks.edit(other, shared, {:share, "alice"})
    json = export([list("My tasks", [task("Private")])])
    request = %{user_id: other, event: %{"export_data" => json}}
    TasksPage.command(:import_lists, request, %Hologram.Server{})
    assert Tasks.workspace(ctx.user).tasks == []

    login = %{event: %{"username" => "alice", "password" => ctx.password}}
    server = TasksPage.command(:authenticate, login, %Hologram.Server{})
    TasksPage.command(:import_lists, request, server)
    assert [%{title: "Private"}] = Tasks.workspace(ctx.user).tasks
    assert Tasks.workspace(other).tasks == []

    assert {:ok, %{created: 1, first: private}} = MicrosoftToDo.import_lists(other, json, true)
    refute Tasks.workspace(other, private).active.shared
    assert Tasks.workspace(other, shared).tasks == []
  end

  test "invalid input and ambiguous private destinations cannot leave a partial import", %{
    user: user
  } do
    valid = list("New", [task("First")])

    for json <- [
          "not JSON",
          export([valid, list("Bad", [task("")])]),
          export(List.duplicate(valid, 51))
        ] do
      assert {:error, _} = MicrosoftToDo.import_lists(user, json, true)
    end

    {:ok, _} = Tasks.create_list(user, "MY TASKS")

    assert {:error, _} =
             MicrosoftToDo.import_lists(user, export([valid, list("My tasks", [])]), true)

    assert length(Tasks.workspace(user).lists) == 2
  end
end
