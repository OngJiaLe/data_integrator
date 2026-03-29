defmodule DataIntegrator.Ingestion.ProcessingLog do
  @moduledoc """
  Schema for per-row processing audit trail.

  Each log entry tracks whether a CSV row was processed successfully
  or failed, along with the raw data and any error message.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias DataIntegrator.Ingestion.Upload
  alias DataIntegrator.Catalog.Product

  schema "processing_logs" do
    belongs_to :upload, Upload
    belongs_to :product, Product

    field :row_number, :integer
    field :raw_data, :map
    field :status, Ecto.Enum, values: [:success, :error]
    field :error_message, :string

    timestamps()
  end

  @doc false
  def changeset(log, attrs) do
    log
    |> cast(attrs, [:upload_id, :product_id, :row_number, :raw_data, :status, :error_message])
    |> validate_required([:upload_id, :row_number, :status])
    |> foreign_key_constraint(:upload_id)
    |> foreign_key_constraint(:product_id)
  end
end
