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

  test "preserves long Microsoft task and step titles", %{user: user} do
    title = String.duplicate("a", 252)
    step = String.duplicate("ü", 255)
    item = Map.put(task(title), :checklistItems, [%{displayName: step, isChecked: false}])
    json = export([list("Long", [item])])
    assert {:ok, %{first: id}} = MicrosoftToDo.import_lists(user, json)
    assert [%{title: ^title, subtasks: [%{title: ^step}]}] = Tasks.workspace(user, id).tasks
  end

  test "tasks and checklist steps each keep their own completion state", %{user: user} do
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

    assert {:ok, %{first: id, added: 7, done: 3, duplicates: 0}} =
             MicrosoftToDo.import_lists(user, json)

    assert [
             %{title: "Tickets", starred: true},
             %{
               title: "Pack",
               done: false,
               subtasks: [
                 %{title: "Boots", done: false},
                 %{title: "Map", done: true}
               ]
             },
             %{title: "Finished", done: true, subtasks: [%{title: "Old", done: false}]},
             %{title: "Closed", done: true}
           ] = Tasks.workspace(user, id).tasks

    assert {:ok, %{added: 0, done: 0, duplicates: 7}} = MicrosoftToDo.import_lists(user, json)
  end

  test "import a large checklist batch without truncating tasks or steps", %{user: user} do
    tasks =
      for i <- 1..2_500 do
        step = %{displayName: "Review", isChecked: true}
        Map.put(task("Task #{i}"), :checklistItems, [step])
      end

    json = export([list("Backlog", tasks)])
    assert {:ok, %{first: id, added: 5_000, done: 2_500}} = MicrosoftToDo.import_lists(user, json)

    imported = Tasks.workspace(user, id).tasks
    assert length(imported) == 2_500
    assert Enum.all?(imported, &match?(%{subtasks: [%{title: "Review", done: true}]}, &1))
  end

  test "deduplicate steps per parent and add new steps to existing tasks", %{user: user} do
    trip = fn title ->
      Map.put(task(title), :checklistItems, [
        %{displayName: "Map", isChecked: false},
        %{displayName: " map ", isChecked: true}
      ])
    end

    {:ok, %{first: id}} = MicrosoftToDo.import_lists(user, export([list("Trip", [task("Walk")])]))
    json = export([list("Trip", [trip.("Walk"), trip.("Drive"), task("Map")])])
    assert {:ok, %{added: 4, duplicates: 3}} = MicrosoftToDo.import_lists(user, json)
    assert {:ok, %{added: 0, duplicates: 7}} = MicrosoftToDo.import_lists(user, json)

    assert [
             %{title: "Drive", subtasks: [%{title: "Map"}]},
             %{title: "Map", subtasks: []},
             %{title: "Walk", subtasks: [%{title: "Map"}]}
           ] = Tasks.workspace(user, id).tasks
  end

  test "reimport nests flat steps in place without undoing local changes", %{user: user} do
    {:ok, %{first: id}} =
      MicrosoftToDo.import_lists(user, export([list("Trip", [task("Pack"), task("Tent")])]))

    [_, tent] = Tasks.workspace(user, id).tasks
    {:ok, _} = Tasks.edit(user, id, {:toggle, tent.id})
    {:ok, _} = Tasks.edit(user, id, {:add, "Other"})
    pack = Map.put(task("Pack"), :checklistItems, [%{displayName: "Tent", isChecked: false}])
    json = export([list("Trip", [pack])])
    assert {:ok, %{nested: 1, added: 0}} = MicrosoftToDo.import_lists(user, json)
    assert {:ok, %{nested: 0, added: 0}} = MicrosoftToDo.import_lists(user, json)

    assert [%{title: "Other"}, %{title: "Pack", subtasks: [step]}] =
             Tasks.workspace(user, id).tasks

    assert step.id == tent.id and step.done
  end

  test "an ambiguous parent rolls back the batch instead of guessing", %{user: user} do
    id = Tasks.workspace(user).active.id
    for title <- ["Pack", "PACK"], do: Tasks.edit(user, id, {:add, title})
    pack = Map.put(task("Pack"), :checklistItems, [%{displayName: "Tent", isChecked: false}])
    json = export([list("Trip", []), list("My tasks", [pack])])
    assert {:error, _} = MicrosoftToDo.import_lists(user, json)
    assert length(Tasks.workspace(user).lists) == 1
    assert [%{subtasks: []}, %{subtasks: []}] = Tasks.workspace(user).tasks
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

    assert {:ok, %{created: 1, added: 3, duplicates: 3}} = MicrosoftToDo.import_lists(user, json)
    assert {:ok, %{created: 0, added: 0, duplicates: 6}} = MicrosoftToDo.import_lists(user, json)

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

    assert {:ok, %{created: 1, first: private}} = MicrosoftToDo.import_lists(other, json)
    refute Tasks.workspace(other, private).active.shared
    assert Tasks.workspace(other, shared).tasks == []
  end

  test "the import limit counts bytes and rejects the entire oversized batch", %{user: user} do
    json = export([list("Café", [task("Private")])])
    at_limit = json <> :binary.copy(" ", 5_000_000 - byte_size(json))

    assert {:error, _} = MicrosoftToDo.import_lists(user, at_limit <> " ")
    assert length(Tasks.workspace(user).lists) == 1
    assert {:ok, %{created: 1, added: 1}} = MicrosoftToDo.import_lists(user, at_limit)
  end

  test "invalid input and ambiguous private destinations cannot leave a partial import", %{
    user: user
  } do
    valid = list("New", [task("First")])

    for json <- [
          "not JSON",
          export([valid, list("Bad", [task("")])]),
          export([valid, list("Bad", [%{title: "Missing status", status: "unknown"}])]),
          export(List.duplicate(valid, 51))
        ] do
      assert {:error, _} = MicrosoftToDo.import_lists(user, json)
    end

    {:ok, _} = Tasks.create_list(user, "MY TASKS")

    assert {:error, _} =
             MicrosoftToDo.import_lists(user, export([valid, list("My tasks", [])]))

    assert length(Tasks.workspace(user).lists) == 2
  end
end
