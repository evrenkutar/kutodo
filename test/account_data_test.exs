defmodule KuToDo.AccountDataTest do
  use ExUnit.Case
  alias KuToDo.{AccountData, Accounts, Repo, Tasks}

  test "verified export and deletion respect sharing, sessions and offline identity" do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    password = Base.encode64(:crypto.strong_rand_bytes(18))
    {:ok, owner} = Accounts.register("owner", password)
    {:ok, member} = Accounts.register("guest", password)
    private = Tasks.workspace(member).active.id
    {:ok, list} = Tasks.create_list(owner, "Shared")
    {:ok, _} = Tasks.edit(owner, list, {:share, "guest"})
    {:ok, _} = Tasks.edit(owner, list, {:add, "Shared item"})
    {:ok, _} = Tasks.edit(member, private, {:add, "Member secret"})
    assert {:error, :account_mismatch} = AccountData.export(owner, "guest")
    assert {:ok, data} = AccountData.export(owner, "owner")
    assert Jason.encode!(data) =~ "Shared item"
    refute Jason.encode!(data) =~ "Member secret"

    assert {:error, {:transfer_required, [^list]}} =
             AccountData.delete(owner, "owner", :delete_private_lists)

    token = Accounts.start_session(owner)
    assert {:ok, 1} = AccountData.revoke_sessions(owner, "owner")
    refute Accounts.current_user(owner, token)
    token = Accounts.start_session(owner)
    {:ok, _} = Tasks.edit(member, list, {:revoke, "owner"})
    assert {:ok, :deleted} = AccountData.delete(owner, "owner", :delete_private_lists)
    refute Accounts.current_user(owner, token)
    assert {:error, _} = Accounts.register("Owner", password)
    assert [%{title: "Shared item"}] = Tasks.workspace(member, list).tasks
  end

  test "a new account cannot inherit the last deleted account's iOS cache key" do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    password = Base.encode64(:crypto.strong_rand_bytes(18))
    {:ok, old_id} = Accounts.register("former", password)
    assert {:ok, :deleted} = AccountData.delete(old_id, "former", :delete_private_lists)
    {:ok, new_id} = Accounts.register("new_user", password)
    refute new_id == old_id
  end

  test "sign-in budget is per normalized name and the failure is generic" do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    password = Base.encode64(:crypto.strong_rand_bytes(18))
    {:ok, _} = Accounts.register("budget", password)
    for _ <- 1..12, do: assert(KuToDo.LoginLimit.allow?("budget"))
    assert Accounts.sign_in(" Budget ", password) == Accounts.sign_in("missing", password)
  end
end
