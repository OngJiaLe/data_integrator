defmodule DataIntegrator.Ingestion.Upload do
  @moduledoc """
  Schema for tracking CSV file uploads and their processing status.

  Status uses Ecto.Enum with values: :pending, :processing, :completed, :failed
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias DataIntegrator.Ingestion.ProcessingLog

  schema "uploads" do
    field :filename, :string
    field :original_filename, :string
    field :file_path, :string
    field :file_size, :integer
    field :status, Ecto.Enum, values: [:pending, :processing, :completed, :failed], default: :pending
    field :error_message, :string
    field :total_rows, :integer
    field :successful_rows, :integer, default: 0
    field :failed_rows, :integer, default: 0
    field :processed_at, :utc_datetime

    has_many :processing_logs, ProcessingLog

    timestamps()
  end

  @doc false
  def changeset(upload, attrs) do
    upload
    |> cast(attrs, [
      :filename,
      :original_filename,
      :file_path,
      :file_size,
      :status,
      :error_message,
      :total_rows,
      :successful_rows,
      :failed_rows,
      :processed_at
    ])
    |> validate_required([:filename, :original_filename, :file_path])
  end
end
