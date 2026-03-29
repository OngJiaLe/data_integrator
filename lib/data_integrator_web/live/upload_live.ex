defmodule DataIntegratorWeb.UploadLive do
  @moduledoc """
  LiveView for the upload dashboard.

  Allows users to upload CSV files, tracks processing status in real-time,
  and shows processing logs for each upload.
  """
  use DataIntegratorWeb, :live_view

  alias DataIntegrator.Ingestion
  alias DataIntegrator.Workers.CsvProcessor

  @uploads_dir "priv/uploads"

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Ingestion.subscribe_to_uploads()

    File.mkdir_p!(@uploads_dir)

    {:ok,
     socket
     |> assign(:uploads_list, Ingestion.list_uploads())
     |> assign(:selected_upload_id, nil)
     |> assign(:selected_logs, [])
     |> allow_upload(:csv_file,
       accept: ~w(.csv),
       max_entries: 1,
       max_file_size: 10_000_000
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-6xl mx-auto py-8 px-4">
      <div class="flex items-center justify-between mb-8">
        <div>
          <h1 class="text-3xl font-bold text-base-content">Data Integration</h1>
          <p class="text-base-content/60 mt-1">Upload CSV files to import product data</p>
        </div>
        <.link navigate={~p"/products"} class="btn btn-outline btn-sm">
          View Products →
        </.link>
      </div>

      <%!-- Upload Form --%>
      <div class="card bg-base-200 shadow-lg mb-8">
        <div class="card-body">
          <h2 class="card-title text-lg">Upload CSV File</h2>
          <form id="upload-form" phx-change="validate" phx-submit="save" class="space-y-4">
            <div class="border-2 border-dashed border-base-300 rounded-xl p-8 text-center hover:border-primary transition-colors">
              <.live_file_input upload={@uploads.csv_file} class="file-input file-input-bordered file-input-primary w-full max-w-xs" />
              <p class="text-sm text-base-content/50 mt-2">CSV files only, max 10MB</p>
            </div>

            <%!-- Upload entries --%>
            <%= for entry <- @uploads.csv_file.entries do %>
              <div class="flex items-center gap-4 bg-base-100 rounded-lg p-3">
                <div class="flex-1">
                  <p class="font-medium"><%= entry.client_name %></p>
                  <p class="text-sm text-base-content/50"><%= format_bytes(entry.client_size) %></p>
                </div>
                <progress class="progress progress-primary w-32" value={entry.progress} max="100">
                  <%= entry.progress %>%
                </progress>
                <button type="button" phx-click="cancel-upload" phx-value-ref={entry.ref} class="btn btn-ghost btn-sm btn-circle">
                  ✕
                </button>
              </div>
            <% end %>

            <%!-- Upload errors --%>
            <%= for {_ref, msg} <- @uploads.csv_file.errors do %>
              <div class="alert alert-error">
                <span><%= Phoenix.Naming.humanize(msg) %></span>
              </div>
            <% end %>

            <button type="submit" class="btn btn-primary" disabled={@uploads.csv_file.entries == []}>
              <svg xmlns="http://www.w3.org/2000/svg" class="h-5 w-5" viewBox="0 0 20 20" fill="currentColor">
                <path fill-rule="evenodd" d="M3 17a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zM6.293 6.707a1 1 0 010-1.414l3-3a1 1 0 011.414 0l3 3a1 1 0 01-1.414 1.414L11 5.414V13a1 1 0 11-2 0V5.414L7.707 6.707a1 1 0 01-1.414 0z" clip-rule="evenodd" />
              </svg>
              Upload & Process
            </button>
          </form>
        </div>
      </div>

      <%!-- Uploads Table --%>
      <div class="card bg-base-200 shadow-lg">
        <div class="card-body">
          <h2 class="card-title text-lg mb-4">Upload History</h2>

          <%= if @uploads_list == [] do %>
            <div class="text-center py-12 text-base-content/40">
              <p class="text-lg">No uploads yet</p>
              <p class="text-sm">Upload a CSV file to get started</p>
            </div>
          <% else %>
            <div class="overflow-x-auto">
              <table class="table table-zebra">
                <thead>
                  <tr>
                    <th>File</th>
                    <th>Size</th>
                    <th>Status</th>
                    <th>Rows</th>
                    <th>Uploaded</th>
                    <th></th>
                  </tr>
                </thead>
                <tbody>
                  <%= for upload <- @uploads_list do %>
                    <tr class="hover">
                      <td class="font-medium"><%= upload.original_filename %></td>
                      <td><%= format_bytes(upload.file_size) %></td>
                      <td><.status_badge status={upload.status} /></td>
                      <td>
                        <%= if upload.total_rows do %>
                          <span class="text-success"><%= upload.successful_rows %></span>
                          /
                          <span class="text-error"><%= upload.failed_rows %></span>
                          /
                          <span><%= upload.total_rows %></span>
                        <% else %>
                          <span class="text-base-content/40">—</span>
                        <% end %>
                      </td>
                      <td class="text-sm text-base-content/60">
                        <%= Calendar.strftime(upload.inserted_at, "%Y-%m-%d %H:%M") %>
                      </td>
                      <td>
                        <%= if upload.status in [:completed, :failed] do %>
                          <button
                            phx-click="toggle-logs"
                            phx-value-id={upload.id}
                            class="btn btn-ghost btn-xs"
                          >
                            <%= if @selected_upload_id == upload.id, do: "Hide", else: "Logs" %>
                          </button>
                        <% end %>
                      </td>
                    </tr>

                    <%!-- Expanded logs row --%>
                    <%= if @selected_upload_id == upload.id do %>
                      <tr>
                        <td colspan="6" class="bg-base-100 p-4">
                          <.processing_logs_table logs={@selected_logs} />
                        </td>
                      </tr>
                    <% end %>
                  <% end %>
                </tbody>
              </table>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # ── Components ──────────────────────────────────────────

  defp status_badge(assigns) do
    ~H"""
    <span class={[
      "badge badge-sm",
      status_class(@status)
    ]}>
      <%= if @status == :processing do %>
        <span class="loading loading-spinner loading-xs mr-1"></span>
      <% end %>
      <%= Phoenix.Naming.humanize(@status) %>
    </span>
    """
  end

  defp status_class(:pending), do: "badge-warning"
  defp status_class(:processing), do: "badge-info"
  defp status_class(:completed), do: "badge-success"
  defp status_class(:failed), do: "badge-error"

  defp processing_logs_table(assigns) do
    ~H"""
    <div class="overflow-x-auto max-h-64 overflow-y-auto">
      <table class="table table-xs">
        <thead class="sticky top-0 bg-base-100">
          <tr>
            <th>Row</th>
            <th>Status</th>
            <th>Product</th>
            <th>Details</th>
          </tr>
        </thead>
        <tbody>
          <%= for log <- @logs do %>
            <tr>
              <td><%= log.row_number %></td>
              <td>
                <span class={if log.status == :success, do: "badge badge-xs badge-success", else: "badge badge-xs badge-error"}>
                  <%= log.status %>
                </span>
              </td>
              <td>
                <%= if log.product, do: "#{log.product.sku} — #{log.product.name}", else: "—" %>
              </td>
              <td class="text-xs">
                <%= if log.error_message, do: log.error_message, else: "OK" %>
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  # ── Event Handlers ──────────────────────────────────────

  @impl true
  def handle_event("validate", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("save", _params, socket) do
    uploaded_files =
      consume_uploaded_entries(socket, :csv_file, fn %{path: temp_path}, entry ->
        # Generate a unique filename
        filename = "#{System.unique_integer([:positive])}_#{entry.client_name}"
        dest = Path.join(@uploads_dir, filename)
        File.cp!(temp_path, dest)

        {:ok, upload} =
          Ingestion.create_upload(%{
            filename: filename,
            original_filename: entry.client_name,
            file_path: dest,
            file_size: entry.client_size
          })

        # Enqueue Oban job
        %{"upload_id" => upload.id}
        |> CsvProcessor.new()
        |> Oban.insert()

        {:ok, upload}
      end)

    {:noreply,
     socket
     |> assign(:uploads_list, Ingestion.list_uploads())
     |> put_flash(:info, "#{length(uploaded_files)} file(s) uploaded and queued for processing")}
  end

  @impl true
  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :csv_file, ref)}
  end

  @impl true
  def handle_event("toggle-logs", %{"id" => id}, socket) do
    upload_id = String.to_integer(id)

    if socket.assigns.selected_upload_id == upload_id do
      {:noreply, assign(socket, selected_upload_id: nil, selected_logs: [])}
    else
      logs = Ingestion.get_logs_for_upload(upload_id)
      {:noreply, assign(socket, selected_upload_id: upload_id, selected_logs: logs)}
    end
  end

  # ── PubSub Handler ──────────────────────────────────────

  @impl true
  def handle_info({:upload_updated, _upload}, socket) do
    uploads = Ingestion.list_uploads()

    # Refresh selected logs if viewing a completed upload
    socket =
      if socket.assigns.selected_upload_id do
        logs = Ingestion.get_logs_for_upload(socket.assigns.selected_upload_id)
        assign(socket, selected_logs: logs)
      else
        socket
      end

    {:noreply, assign(socket, uploads_list: uploads)}
  end

  # ── Helpers ─────────────────────────────────────────────

  defp format_bytes(nil), do: "—"
  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"
end
