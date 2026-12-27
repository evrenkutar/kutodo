defmodule KuToDo.Repo.Migrations.CreateProfilePictures do
  use Ecto.Migration

  def change do
    create table(:profile_pictures, primary_key: false) do
      add :user_id, references(:users, on_delete: :delete_all), primary_key: true
      add :key, :string, null: false
      add :png, :binary, null: false
    end

    create unique_index(:profile_pictures, [:key])
  end
end
