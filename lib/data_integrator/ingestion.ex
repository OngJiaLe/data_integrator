defmodule DataIntegrator.Ingestion do
  @moduledoc """
  The Ingestion context manages file uploads and processing logs.
  """
  import Ecto.Query

  alias DataIntegrator.Repo
  alias DataIntegrator.Ingestion.{Upload, ProcessingLog}

  # ── Uploads ─────────────────────────────────────────────

  @doc "List all uploads ordered by newest first."
  def list_uploads do
    Upload
    |> order_by(desc: :id)
    |> Repo.all()
  end

  @doc "Get a single upload by ID with processing logs preloaded."
  def get_upload!(id) do
    Upload
    |> Repo.get!(id)
    |> Repo.preload(processing_logs: :product)
  end

  @doc "Create a new upload record."
  def create_upload(attrs) do
    %Upload{}
    |> Upload.changeset(attrs)
    |> Repo.insert()
  end

  @doc "Update an upload record (e.g. status, row counts)."
  def update_upload(%Upload{} = upload, attrs) do
    upload
    |> Upload.changeset(attrs)
    |> Repo.update()
  end

  # ── Processing Logs ─────────────────────────────────────

  @doc "Create a processing log entry for a single row."
  def create_processing_log(attrs) do
    %ProcessingLog{}
    |> ProcessingLog.changeset(attrs)
    |> Repo.insert()
  end

  @doc "Get all processing logs for a given upload."
  def get_logs_for_upload(upload_id) do
    ProcessingLog
    |> where(upload_id: ^upload_id)
    |> order_by(:row_number)
    |> preload(:product)
    |> Repo.all()
  end

  @doc "Get summary stats for an upload."
  def get_upload_stats(upload_id) do
    query =
      from l in ProcessingLog,
        where: l.upload_id == ^upload_id,
        group_by: l.status,
        select: {l.status, count(l.id)}

    query
    |> Repo.all()
    |> Map.new()
  end

  # ── PubSub Helpers ──────────────────────────────────────

  @topic "uploads"

  @doc "Broadcast an upload status change."
  def broadcast_upload_update(%Upload{} = upload) do
    Phoenix.PubSub.broadcast(
      DataIntegrator.PubSub,
      @topic,
      {:upload_updated, upload}
    )
  end

  @doc "Subscribe to upload status changes."
  def subscribe_to_uploads do
    Phoenix.PubSub.subscribe(DataIntegrator.PubSub, @topic)
  end
end
