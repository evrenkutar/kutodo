defmodule KuToDo.Repo.Migrations.CreateSyncReceipts do
  use Ecto.Migration

  def change do
    create table(:sync_receipts, primary_key: false) do
      add :user_id, references(:users, on_delete: :delete_all), primary_key: true
      add :operation, :string, primary_key: true
      add :task_id, references(:tasks, on_delete: :nilify_all)
    end

    create unique_index(:sync_receipts, [:task_id])
  end
end
