defmodule KuToDo.SessionKey do
  @moduledoc false

  def load!(database) do
    path = database <> ".secret_key_base"
    unless File.exists?(path), do: create!(path)

    case File.read!(path) do
      <<key::binary-size(64)>> -> Base.encode64(key)
      _ -> raise "Invalid session signing key in #{path}; restore it from backup"
    end
  end

  defp create!(path) do
    # Publish a complete private file without replacing another startup's key.
    tmp = path <> "." <> Base.url_encode64(:crypto.strong_rand_bytes(12))
    file = File.open!(tmp, [:write, :binary, :exclusive])

    try do
      File.chmod!(tmp, 0o600)
      :ok = IO.binwrite(file, :crypto.strong_rand_bytes(64))
      :ok = :file.sync(file)

      case File.ln(tmp, path) do
        :ok -> :ok
        {:error, :eexist} -> :ok
        {:error, reason} -> raise File.Error, reason: reason, action: "create", path: path
      end
    after
      File.close(file)
      File.rm!(tmp)
    end
  end
end
