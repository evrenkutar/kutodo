# MIX_ENV=test mix run --no-start scripts/check_restore.exs
# Synthetic data only. The one-use key deliberately expires with this process.
alias KuToDo.{AccountData, Accounts, Repo, Tasks}

unless Mix.env() == :test and is_nil(Process.whereis(Repo)) do
  raise "Use MIX_ENV=test mix run --no-start scripts/check_restore.exs"
end

for app <- [:ecto_sqlite3, :argon2_elixir] do
  {:ok, _} = Application.ensure_all_started(app)
end

with_db = fn path, pool_size, action ->
  {:ok, pid} =
    Repo.start_link(database: path, pool: DBConnection.ConnectionPool, pool_size: pool_size)

  try do
    action.()
  after
    Supervisor.stop(pid)
  end
end

dir = Path.join(System.tmp_dir!(), "kutodo-" <> Base.encode16(:crypto.strong_rand_bytes(12)))
File.mkdir!(dir)

try do
  File.chmod!(dir, 0o700)
  snapshot = Path.join(dir, "snapshot.db")
  restored = Path.join(dir, "restore.db")
  encrypted = Path.join(dir, "backup.bin")
  password = Base.encode64(:crypto.strong_rand_bytes(24))

  source = Path.join(dir, "source.db")
  :ok = Ecto.Adapters.SQLite3.storage_up(database: source, journal_mode: :wal)

  {owner, guest, list, token} =
    with_db.(source, 2, fn ->
      Ecto.Migrator.run(Repo, :up, all: true, log: false)
      {:ok, owner} = Accounts.register("host", password)
      {:ok, guest} = Accounts.register("guest", password)
      {:ok, list} = Tasks.create_list(owner, "Survivor")
      {:ok, _} = Tasks.edit(owner, list, {:share, "guest"})
      {:ok, _} = Tasks.edit(owner, list, {:add, "Keep"})
      token = Accounts.start_session(owner)
      Accounts.start_session(guest)
      Repo.query!("VACUUM INTO ?", [snapshot])
      {:ok, _} = Tasks.edit(owner, list, {:revoke, "guest"})
      {:ok, :deleted} = AccountData.delete(guest, "guest", :delete_private_lists)
      {owner, guest, list, token}
    end)

  key = :crypto.strong_rand_bytes(32)
  iv = :crypto.strong_rand_bytes(12)
  aad = "kutodo-restore-drill"

  {ciphertext, tag} =
    :crypto.crypto_one_time_aead(:aes_256_gcm, key, iv, File.read!(snapshot), aad, true)

  File.write!(encrypted, ciphertext)
  File.rm!(snapshot)
  backup = File.read!(encrypted)
  :error = :crypto.crypto_one_time_aead(:aes_256_gcm, key, iv, backup <> <<0>>, aad, tag, false)

  File.write!(
    restored,
    :crypto.crypto_one_time_aead(:aes_256_gcm, key, iv, backup, aad, tag, false)
  )

  with_db.(restored, 1, fn ->
    # The old snapshot predates the revocation. Replay the synthetic journal before opening ingress.
    %{id: ^owner} = Accounts.current_user(owner, token)
    true = Enum.any?(Tasks.visible_lists(guest), &(&1.id == list))
    %{num_rows: 2} = Repo.query!("DELETE FROM sessions")
    {:ok, _} = Tasks.edit(owner, list, {:revoke, "guest"})
    {:ok, :deleted} = AccountData.delete(guest, "guest", :delete_private_lists)
    nil = Accounts.current_user(owner, token)
    {:error, _} = Accounts.register("guest", password)
    [] = Repo.query!("SELECT id FROM users WHERE id = ?", [guest]).rows
    [%{title: "Keep"}] = Tasks.workspace(owner, list).tasks
    [["ok"]] = Repo.query!("PRAGMA integrity_check").rows
    [] = Repo.query!("PRAGMA foreign_key_check").rows
  end)

  IO.puts(
    "OK authenticated restore, tamper rejection, session reset, revocation and erasure replay"
  )
after
  File.rm_rf!(dir)
end
