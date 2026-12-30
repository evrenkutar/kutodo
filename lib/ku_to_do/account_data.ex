defmodule KuToDo.AccountData do
  @moduledoc "Operator-only tools for verified requests. Never expose these functions as commands."
  alias KuToDo.{Repo, Tasks}

  def export(id, username) do
    verified(id, username, fn ->
      lists =
        for list <- Tasks.visible_lists(id) do
          board = Tasks.workspace(id, list.id)
          %{list: list, tasks: board.tasks, members: board.members}
        end

      picture =
        case Repo.query!("SELECT png FROM profile_pictures WHERE user_id = ?", [id]).rows do
          [[png]] -> Base.encode64(png)
          [] -> nil
        end

      {:ok, %{username: username, lists: lists, picture_png_base64: picture}}
    end)
  end

  def revoke_sessions(id, username) do
    verified(id, username, fn ->
      {:ok, Repo.query!("DELETE FROM sessions WHERE user_id = ?", [id]).num_rows}
    end)
  end

  def delete(id, username, :delete_private_lists) do
    verified(id, username, fn ->
      # Deleting an owner cascades to lists. Require an explicit handoff first.
      sql =
        "SELECT DISTINCT l.id FROM lists l JOIN memberships m ON m.list_id = l.id WHERE l.owner_id = ?"

      case Repo.query!(sql, [id]).rows do
        [] ->
          Repo.query!("INSERT INTO retired_usernames (digest) VALUES (?)", [
            :crypto.hash(:sha256, username)
          ])

          %{num_rows: 1} =
            Repo.query!("DELETE FROM users WHERE id = ? AND username = ?", [id, username])

          {:ok, :deleted}

        rows ->
          {:error, {:transfer_required, List.flatten(rows)}}
      end
    end)
  end

  defp verified(id, username, action) when is_integer(id) and is_binary(username) do
    Repo.transact(fn ->
      case Repo.query!("SELECT id FROM users WHERE id = ? AND username = ?", [id, username]).rows do
        [[^id]] -> action.()
        [] -> {:error, :account_mismatch}
      end
    end)
  end
end
