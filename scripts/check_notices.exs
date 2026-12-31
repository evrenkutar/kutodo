Code.require_file("notice_check.exs", __DIR__)
alias KuToDoWeb.Endpoint

get =
  case System.argv() do
    [] ->
      fn path ->
        conn = Plug.Test.conn(:get, path) |> Endpoint.call(Endpoint.init([]))
        unless conn.status == 200, do: raise("#{path}: HTTP #{conn.status}")
        conn.resp_body
      end

    ["--origin", origin] ->
      %URI{scheme: "https", host: host, userinfo: nil, path: path, query: nil, fragment: nil} =
        URI.new!(origin)

      unless host not in [nil, ""] and path in [nil, "/"], do: raise("Expected HTTPS origin")

      fn path ->
        url = String.trim_trailing(origin, "/") <> path

        args =
          ~w(-q --silent --show-error --fail --max-time 20 --proto =https --write-out %{http_code})

        {response, exit_code} = System.cmd("curl", args ++ [url])
        unless exit_code == 0, do: raise("#{path}: curl failed with exit code #{exit_code}")
        {body, status} = String.split_at(response, -3)
        unless status == "200", do: raise("#{path}: HTTP #{status}")
        body
      end
  end

:ok = KuToDo.NoticeCheck.run!(get, System.get_env())
IO.puts("OK signed-out links, configured operator, contact, service details and bundled notices")
