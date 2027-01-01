defmodule KuToDoWeb.MobileAPITest do
  use ExUnit.Case
  alias KuToDo.{Accounts, Repo, Tasks}
  alias KuToDoWeb.Endpoint

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    {user, token} = login("owner")
    %{user: user, token: token, list: Tasks.workspace(user).active.id}
  end

  test "picture access follows shared list membership", %{token: token, list: list} do
    {_, other} = login("viewer")
    pixels = Base.encode64(:binary.copy(<<0, 0, 0, 255>>, 96 * 96))
    assert {200, %{"picture" => key}} = request(:put, "/profile/picture", token, %{rgba: pixels})
    assert {404, _} = request(:get, "/pictures/#{key}", other)

    assert {200, _} =
             request(:post, "/lists/#{list}/actions", token, %{kind: "share", value: "viewer"})

    assert {200, %{"pictures" => %{"owner" => ^key}}} = request(:get, "/lists/#{list}", other)
    assert {200, %{"png" => png}} = request(:get, "/pictures/#{key}", other)
    assert <<137, "PNG", _::binary>> = Base.decode64!(png)
    assert {200, _} = request(:delete, "/profile/picture", token)
    assert {404, _} = request(:get, "/pictures/#{key}", other)
  end

  test "a failed move does not prevent a later personal star", %{token: token, list: list} do
    {other, _} = login("other")
    target = Tasks.workspace(other).active.id
    id = Ecto.UUID.generate()
    key = Ecto.UUID.generate()

    ops = [
      %{key: id, kind: "add", value: "Pack"},
      %{key: key, kind: "move", id: id, value: target, base: ["", []]},
      %{key: Ecto.UUID.generate(), kind: "starred", id: id, value: true}
    ]

    assert {200,
            %{"errors" => [%{"key" => ^key}], "tasks" => [%{"id" => ^id, "starred" => true}]}} =
             request(:post, "/lists/#{list}/sync", token, %{operations: ops})

    assert Tasks.workspace(other).tasks == []
  end

  defp login(name) do
    password = Base.encode64(:crypto.strong_rand_bytes(18))
    {:ok, id} = Accounts.register(name, password)

    {201, %{"token" => token, "user" => %{"id" => ^id}}} =
      request(:post, "/session", nil, %{username: name, password: password})

    {id, token}
  end

  defp request(method, path, token, body \\ nil) do
    data = if is_binary(body), do: body, else: Jason.encode!(body)

    conn =
      Plug.Test.conn(method, "/api/v1" <> path, data)
      |> Plug.Conn.put_req_header("content-type", "application/json")

    conn =
      if token,
        do: Plug.Conn.put_req_header(conn, "authorization", "Bearer " <> token),
        else: conn

    response = Endpoint.call(conn, Endpoint.init([]))
    assert ["no-store"] == Plug.Conn.get_resp_header(response, "cache-control")
    {response.status, Jason.decode!(response.resp_body)}
  end

  test "sessions require a valid bearer and can be revoked", %{token: token} do
    assert {401, _} = request(:get, "/lists", nil)
    assert {401, _} = request(:get, "/session", token <> "x")
    assert {401, _} = request(:post, "/session", nil, %{username: "owner", password: ""})
    assert {200, %{"user" => %{"username" => "owner"}}} = request(:get, "/session", token)
    assert {200, _} = request(:delete, "/session", token)
    assert {401, _} = request(:get, "/lists", token)
  end

  test "members can administer lists and revocation blocks reads and queued edits", %{
    token: token
  } do
    {_, other} = login("other")
    {201, %{"id" => list}} = request(:post, "/lists", token, %{name: "Trip"})
    path = "/lists/#{list}"
    assert {404, _} = request(:get, path, other)
    assert {200, _} = request(:post, path <> "/actions", token, %{kind: "share", value: "other"})

    assert {200, _} =
             request(:post, path <> "/actions", other, %{kind: "rename", value: "Travel"})

    assert {200, %{"lists" => lists}} = request(:get, "/lists", other)
    assert Enum.any?(lists, &(&1["name"] == "Travel"))
    assert {200, _} = request(:post, path <> "/actions", token, %{kind: "revoke", value: "other"})
    assert {404, _} = request(:get, path, other)
    op = %{key: Ecto.UUID.generate(), kind: "add", value: "Late edit"}
    assert {404, _} = request(:post, path <> "/sync", other, %{operations: [op]})
    assert {404, _} = request(:delete, path, other)
    assert {200, %{"tasks" => []}} = request(:get, path, token)
    assert {200, _} = request(:delete, path, token)
    assert {404, _} = request(:get, path, token)
  end

  test "task and step dates sync independently and a retry cannot undo a later clear", %{
    token: token,
    list: list
  } do
    path = "/lists/#{list}"
    add = %{key: Ecto.UUID.generate(), kind: "add", value: "Trip"}
    step = %{key: Ecto.UUID.generate(), kind: "step", id: add.key, value: "Book"}

    due = %{
      key: Ecto.UUID.generate(),
      kind: "set_due_date",
      id: add.key,
      value: "2028-03-01T09:00"
    }

    early = %{due | key: Ecto.UUID.generate(), id: step.key, value: "2028-02-29T18:45"}
    edits = %{operations: [add, step, due, early]}
    assert {200, %{"errors" => []}} = request(:post, path <> "/sync", token, edits)

    assert {200,
            %{
              "tasks" => [
                %{
                  "due_date" => "2028-03-01",
                  "due_time" => "09:00",
                  "subtasks" => [%{"due_date" => "2028-02-29", "due_time" => "18:45"}]
                }
              ]
            }} =
             request(:get, path, token)

    all_day = %{due | key: Ecto.UUID.generate(), value: "2028-03-01"}
    clear = %{early | key: Ecto.UUID.generate(), value: ""}

    assert {200, %{"errors" => []}} =
             request(:post, path <> "/sync", token, %{operations: [all_day, clear]})

    assert {200,
            %{
              "tasks" => [
                %{
                  "due_date" => "2028-03-01",
                  "due_time" => nil,
                  "subtasks" => [%{"due_date" => nil, "due_time" => nil}]
                }
              ]
            }} =
             request(:post, path <> "/sync", token, edits)
  end

  test "a lost response can be retried and note conflicts return the server copy", %{
    token: token,
    list: list
  } do
    path = "/lists/#{list}/sync"
    id = Ecto.UUID.generate()
    add = %{key: id, kind: "add", value: "Pack"}
    note = %{key: Ecto.UUID.generate(), kind: "note", id: id, base: "", value: "Passport"}
    step = %{key: Ecto.UUID.generate(), kind: "step", id: id, value: "Check date"}

    for _ <- 1..2 do
      assert {200,
              %{
                "errors" => [],
                "tasks" => [%{"id" => ^id, "note" => "Passport", "subtasks" => [_]}]
              }} = request(:post, path, token, %{operations: [add, note, step]})
    end

    key = Ecto.UUID.generate()
    conflict = %{note | key: key, value: "Tickets"}

    assert {200, %{"errors" => [%{"key" => ^key}], "tasks" => [%{"note" => "Passport"}]}} =
             request(:post, path, token, %{operations: [conflict]})
  end

  test "rejects malformed bodies and duplicate keys before applying edits", %{
    token: token,
    list: list
  } do
    path = "/lists/#{list}/sync"
    op = %{key: Ecto.UUID.generate(), kind: "add", value: "Unexpected"}
    assert {400, _} = request(:post, path, token, "{")
    assert {400, _} = request(:post, path, token, %{operations: [op, op]})
    assert {400, _} = request(:post, path, token, %{operations: [op, nil]})
    assert {200, %{"tasks" => []}} = request(:get, "/lists/#{list}", token)
  end
end
