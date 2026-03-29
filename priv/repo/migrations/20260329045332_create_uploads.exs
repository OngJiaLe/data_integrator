defmodule DataIntegrator.Repo.Migrations.CreateUploads do
  use Ecto.Migration

  def change do
    create table(:uploads) do
      add :filename, :string, null: false
      add :original_filename, :string, null: false
      add :file_path, :string, null: false
      add :file_size, :integer
      add :status, :string, default: "pending"
      add :error_message, :text
      add :total_rows, :integer
      add :successful_rows, :integer, default: 0
      add :failed_rows, :integer, default: 0
      add :processed_at, :utc_datetime

      timestamps()
    end
  end
end
