defmodule KuToDo.Accounts do
  alias KuToDo.Repo

  @session_lifetime 60 * 60 * 24 * 14
  @invalid {:error, "Incorrect username or password."}

  def normalize(name) when is_binary(name) and byte_size(name) <= 128 do
    name |> String.trim() |> String.downcase(:ascii)
  end

  def normalize(_), do: ""

  def register(name, password) do
    username = normalize(name)

    cond do
      not Regex.match?(~r/\A[a-z0-9_]{3,32}\z/, username) ->
        {:error, "Use 3 to 32 letters, numbers or underscores for your username."}

      not valid_password?(password) ->
        {:error, "Use a password of 12 to 128 characters."}

      true ->
        hash = Argon2.hash_pwd_salt(password)

        Repo.transact(fn ->
          # Offline queues are scoped by username and may outlive the account.
          sql = """
          INSERT INTO users (username, password_hash)
          SELECT ?, ? WHERE NOT EXISTS (SELECT 1 FROM retired_usernames WHERE digest = ?)
          ON CONFLICT DO NOTHING RETURNING id
          """

          case Repo.query!(sql, [username, hash, :crypto.hash(:sha256, username)]).rows do
            [[id]] ->
              Repo.query!("INSERT INTO lists (owner_id, name) VALUES (?, 'My tasks')", [id])
              {:ok, id}

            [] ->
              {:error, "Username already taken."}
          end
        end)
    end
  end

  def sign_in(name, password) do
    query = "SELECT id, password_hash FROM users WHERE username = ?"
    username = normalize(name)

    with true <- valid_password?(password),
         true <- byte_size(username) in 3..32,
         true <- KuToDo.LoginLimit.allow?(username),
         [[id, hash]] <- Repo.query!(query, [username]).rows,
         true <- Argon2.verify_pass(password, hash) do
      {:ok, id}
    else
      [] ->
        Argon2.no_user_verify()
        @invalid

      _ ->
        @invalid
    end
  end

  defp valid_password?(value) do
    is_binary(value) and byte_size(value) <= 512 and String.valid?(value) and
      String.length(value) in 12..128
  end

  def session_lifetime, do: @session_lifetime

  def start_session(id) do
    token = Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)
    now = System.system_time(:second)
    Repo.query!("DELETE FROM sessions WHERE expires_at <= ?", [now])

    Repo.query!("INSERT INTO sessions (digest, user_id, expires_at) VALUES (?, ?, ?)", [
      digest(token),
      id,
      now + @session_lifetime
    ])

    token
  end

  def current_user(id, token) when is_integer(id) and is_binary(token) do
    sql = """
    SELECT u.username, COALESCE(p.key, ''), s.expires_at FROM users u JOIN sessions s ON s.user_id = u.id
    LEFT JOIN profile_pictures p ON p.user_id = u.id
    WHERE u.id = ? AND s.digest = ? AND s.expires_at > ?
    """

    case Repo.query!(sql, [id, digest(token), System.system_time(:second)]).rows do
      [[username, picture, expires]] ->
        %{id: id, username: username, picture: picture, expires: expires}

      [] ->
        nil
    end
  end

  def current_user(_, _), do: nil

  def sign_out(token) when is_binary(token) do
    Repo.query!("DELETE FROM sessions WHERE digest = ?", [digest(token)])
    :ok
  end

  def sign_out(_), do: :ok

  defp digest(token), do: :crypto.hash(:sha256, token) |> Base.encode16()
end
