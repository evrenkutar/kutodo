defmodule KuToDo.SessionKeyTest do
  use ExUnit.Case, async: true

  alias KuToDo.SessionKey

  @moduletag :tmp_dir

  test "concurrent first boots and later restarts use one private key", %{tmp_dir: dir} do
    database = Path.join(dir, "kutodo.db")

    boots = for _ <- 1..8, do: Task.async(fn -> SessionKey.load!(database) end)
    keys = Task.await_many(boots)
    key = SessionKey.load!(database)
    assert Enum.all?(keys, &(&1 == key))
    assert Bitwise.band(File.stat!(database <> ".secret_key_base").mode, 0o777) == 0o600
    assert SessionKey.load!(Path.join(dir, "other.db")) != key
  end

  test "a damaged key stops startup instead of silently signing everyone out", %{tmp_dir: dir} do
    database = Path.join(dir, "kutodo.db")
    File.touch!(database <> ".secret_key_base")

    assert_raise RuntimeError, ~r/Invalid session signing key/, fn ->
      SessionKey.load!(database)
    end
  end
end
