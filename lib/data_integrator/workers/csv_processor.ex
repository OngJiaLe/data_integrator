NimbleCSV.define(DataIntegrator.CSV, separator: ",", escape: "\"")

defmodule DataIntegrator.Workers.CsvProcessor do
  @moduledoc """
  Oban worker that processes uploaded CSV files.

  For each row in the CSV:
  1. Finds or creates the Brand by code
  2. Upserts the Product by SKU (price in MYR)
  3. Creates a ProcessingLog entry (success or error)
  4. Updates upload counters and broadcasts status via PubSub
  """
  use Oban.Worker, queue: :csv_processing, max_attempts: 3

  alias DataIntegrator.{Catalog, Ingestion}
  alias DataIntegrator.CSV, as: CsvParser

  require Logger

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"upload_id" => upload_id}}) do
    upload = Ingestion.get_upload!(upload_id)
    {:ok, upload} = Ingestion.update_upload(upload, %{status: :processing})
    Ingestion.broadcast_upload_update(upload)

    # Parse the CSV file
    rows =
      upload.file_path
      |> File.stream!()
      |> CsvParser.parse_stream(skip_headers: false)
      |> Enum.to_list()

    # First row is headers
    [headers | data_rows] = rows
    headers = Enum.map(headers, &String.trim/1)

    total_rows = length(data_rows)
    {successful, failed} = process_rows(upload, headers, data_rows)

    # Finalize
    final_status = if failed == total_rows, do: :failed, else: :completed

    {:ok, upload} =
      Ingestion.update_upload(upload, %{
        status: final_status,
        total_rows: total_rows,
        successful_rows: successful,
        failed_rows: failed,
        processed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    Ingestion.broadcast_upload_update(upload)

    :ok
  end

  defp process_rows(upload, headers, data_rows) do
    data_rows
    |> Enum.with_index(1)
    |> Enum.reduce({0, 0}, fn {row, row_num}, {success_count, fail_count} ->
      raw_data = Enum.zip(headers, row) |> Map.new()

      case process_single_row(raw_data) do
        {:ok, product} ->
          Ingestion.create_processing_log(%{
            upload_id: upload.id,
            row_number: row_num,
            raw_data: raw_data,
            status: :success,
            product_id: product.id
          })

          {success_count + 1, fail_count}

        {:error, reason} ->
          Ingestion.create_processing_log(%{
            upload_id: upload.id,
            row_number: row_num,
            raw_data: raw_data,
            status: :error,
            error_message: reason
          })

          {success_count, fail_count + 1}
      end
    end)
  end

  defp process_single_row(row) do
    with {:ok, brand} <- find_or_create_brand(row),
         {:ok, product} <- upsert_product(brand, row) do
      {:ok, product}
    else
      {:error, %Ecto.Changeset{} = changeset} ->
        {:error, format_changeset_errors(changeset)}

      {:error, reason} when is_binary(reason) ->
        {:error, reason}

      error ->
        {:error, inspect(error)}
    end
  end

  defp find_or_create_brand(row) do
    brand_code = Map.get(row, "brand_code", "") |> String.trim()
    brand_name = Map.get(row, "brand_name", "") |> String.trim()

    if brand_code == "" do
      {:error, "Missing brand_code"}
    else
      Catalog.find_or_create_brand(brand_code, brand_name)
    end
  end

  defp upsert_product(brand, row) do
    sku = Map.get(row, "sku", "") |> String.trim()
    name = Map.get(row, "name", "") |> String.trim()
    price_str = Map.get(row, "price", "0") |> String.trim()
    quantity_str = Map.get(row, "quantity", "0") |> String.trim()

    with {:ok, price} <- parse_price(price_str),
         {:ok, quantity} <- parse_integer(quantity_str, "quantity") do
      Catalog.upsert_product(%{
        brand_id: brand.id,
        name: name,
        sku: sku,
        price: price,
        quantity: quantity
      })
    end
  end

  defp parse_price(price_str) do
    case Decimal.parse(price_str) do
      {decimal, ""} -> {:ok, Money.new(:MYR, decimal)}
      _ -> {:error, "Invalid price: #{price_str}"}
    end
  end

  defp parse_integer(str, field_name) do
    case Integer.parse(str) do
      {int, ""} -> {:ok, int}
      _ -> {:error, "Invalid #{field_name}: #{str}"}
    end
  end

  defp format_changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
    |> Enum.map(fn {field, errors} -> "#{field}: #{Enum.join(errors, ", ")}" end)
    |> Enum.join("; ")
  end
end
