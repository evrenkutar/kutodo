defmodule KuToDo.Repo.Migrations.CreateWorkspace do
  use Ecto.Migration

  def change do
    create table(:users) do
      add :username, :string, null: false
      add :password_hash, :string, null: false
    end

    create unique_index(:users, [:username])

    create table(:sessions, primary_key: false) do
      add :digest, :string, primary_key: true
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :expires_at, :integer, null: false
    end

    create table(:lists) do
      add :owner_id, references(:users, on_delete: :delete_all), null: false
      add :name, :string, null: false
    end

    create index(:lists, [:owner_id])

    create table(:memberships, primary_key: false) do
      add :list_id, references(:lists, on_delete: :delete_all), primary_key: true
      add :user_id, references(:users, on_delete: :delete_all), primary_key: true
    end

    create index(:memberships, [:user_id])

    create table(:tasks) do
      add :list_id, references(:lists, on_delete: :delete_all), null: false
      add :title, :string, null: false
      add :done, :boolean, null: false, default: false
    end

    create index(:tasks, [:list_id])
  end
end
