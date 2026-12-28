defmodule KuToDo.ProfilePictures do
  alias KuToDo.Repo

  @side 96
  @row_bytes @side * 4
  @bytes @side * @row_bytes
  @invalid {:error, "Choose a valid profile picture."}

  # Accept only a fixed square of RGBA pixels. Never store the original file or its metadata.
  def save(user_id, encoded)
      when is_binary(encoded) and byte_size(encoded) == div(@bytes, 3) * 4 do
    with {:ok, pixels} when byte_size(pixels) == @bytes <- Base.decode64(encoded) do
      key = Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)

      sql = """
      INSERT INTO profile_pictures (user_id, key, png) VALUES (?, ?, CAST(? AS BLOB))
      ON CONFLICT(user_id) DO UPDATE SET key = excluded.key, png = excluded.png
      """

      Repo.query!(sql, [user_id, key, png(pixels)])
      {:ok, key}
    else
      _ -> @invalid
    end
  end

  def save(_, _), do: @invalid

  def remove(user_id) do
    Repo.query!("DELETE FROM profile_pictures WHERE user_id = ?", [user_id])
    {:ok, ""}
  end

  def fetch(viewer_id, key) do
    sql = """
    SELECT p.png FROM profile_pictures p WHERE p.key = ? AND
      (p.user_id = ?2 OR EXISTS (
        SELECT 1 FROM lists l
        WHERE (l.owner_id = p.user_id OR l.id IN (SELECT list_id FROM memberships WHERE user_id = p.user_id))
          AND (l.owner_id = ?2 OR l.id IN (SELECT list_id FROM memberships WHERE user_id = ?2))
      ))
    """

    case Repo.query!(sql, [key, viewer_id]).rows do
      [[png]] -> png
      [] -> nil
    end
  end

  defp png(pixels) do
    # PNG color type 6 (RGBA), 8 bits per channel, filter 0 on each scanline.
    header = <<@side::32, @side::32, 8, 6, 0, 0, 0>>
    rows = for <<row::binary-size(@row_bytes) <- pixels>>, do: [0, row]

    IO.iodata_to_binary([
      <<137, "PNG", 13, 10, 26, 10>>,
      chunk("IHDR", header),
      chunk("IDAT", :zlib.compress(rows)),
      chunk("IEND", "")
    ])
  end

  defp chunk(type, data) do
    [<<byte_size(data)::32>>, type, data, <<:erlang.crc32([type, data])::32>>]
  end
end
