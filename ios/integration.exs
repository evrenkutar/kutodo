# Run with `mix run --no-start` to isolate all writes from the configured database.
root = Path.join(System.tmp_dir!(), "kutodo-#{Ecto.UUID.generate()}")
File.mkdir!(root)

try do
  Application.put_env(
    :kutodo,
    KuToDo.Repo,
    Keyword.put(KuToDo.Repo.config(), :database, Path.join(root, "check.sqlite"))
  )

  endpoint = KuToDoWeb.Endpoint
  config = Application.fetch_env!(:kutodo, endpoint)
  http = [ip: {127, 0, 0, 1}, port: 0]
  Application.put_env(:kutodo, endpoint, Keyword.merge(config, server: true, http: http))
  {:ok, _} = Application.ensure_all_started(:kutodo)
  {:ok, {_, port}} = endpoint.server_info(:http)
  password = Base.url_encode64(:crypto.strong_rand_bytes(32))

  for name <- ["traveler", "friend"] do
    {:ok, _} = KuToDo.Accounts.register(name, password)
  end

  {_, 0} =
    System.cmd("swift", ["test", "--package-path", "ios", "--filter", "mobileRoundTrip"],
      env: [{"KUTODO_TEST_PORT", to_string(port)}, {"KUTODO_TEST_PASSWORD", password}],
      into: IO.stream(),
      stderr_to_stdout: true
    )
after
  Application.stop(:kutodo)
  File.rm_rf!(root)
end
