defmodule DataIntegrator.Repo.Migrations.CreateProcessingLogs do
  use Ecto.Migration

  def change do
    create table(:processing_logs) do
      add :upload_id, references(:uploads, on_delete: :delete_all), null: false
      add :row_number, :integer, null: false
      add :raw_data, :map
      add :status, :string, null: false
      add :error_message, :text
      add :product_id, references(:products, on_delete: :nilify_all)

      timestamps()
    end

    create index(:processing_logs, [:upload_id])
    create index(:processing_logs, [:product_id])
  end
end
