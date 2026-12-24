NimbleCSV.define(DataIntegrator.CSV, separator: ",", escape: "\"")

defmodule DataIntegrator.Workers.CsvProcessor do
  @moduledoc """
  Oban worker that processes uploaded CSV files.

  The file's brands and products are looked up first, in one query each, so the number of
  lookups doesn't grow with the number of rows. Then, for each row in the CSV:
  1. Finds or creates the Brand by code
  2. Creates or updates the Product by SKU (price in MYR)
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
    rows = Enum.map(data_rows, fn row -> headers |> Enum.zip(row) |> Map.new() end)

    known = %{
      brands: rows |> column("brand_code") |> Catalog.get_brands_by_code(),
      products: rows |> column("sku") |> Catalog.get_products_by_sku()
    }

    {successful, failed, _known} =
      rows
      |> Enum.with_index(1)
      |> Enum.reduce({0, 0, known}, fn {raw_data, row_num}, {successful, failed, known} ->
        {result, known} = process_single_row(raw_data, known)
        log_row(upload, row_num, raw_data, result)

        case result do
          {:ok, _product} -> {successful + 1, failed, known}
          {:error, _reason} -> {successful, failed + 1, known}
        end
      end)

    {successful, failed}
  end

  defp column(rows, name), do: rows |> Enum.map(&value(&1, name)) |> Enum.uniq()

  defp value(row, name, default \\ ""), do: row |> Map.get(name, default) |> String.trim()

  defp log_row(upload, row_num, raw_data, result) do
    outcome =
      case result do
        {:ok, product} -> %{status: :success, product_id: product.id}
        {:error, reason} -> %{status: :error, error_message: reason}
      end

    %{upload_id: upload.id, row_number: row_num, raw_data: raw_data}
    |> Map.merge(outcome)
    |> Ingestion.create_processing_log()
  end

  # Returns the row's result, and `known` with anything the row created or changed, so that
  # later rows with the same brand or SKU see it.
  defp process_single_row(row, known) do
    case find_or_create_brand(row, known.brands) do
      {:ok, brand} ->
        known = put_in(known.brands[brand.code], brand)

        case save_product(row, brand, known.products) do
          {:ok, product} -> {{:ok, product}, put_in(known.products[product.sku], product)}
          {:error, reason} -> {{:error, format_error(reason)}, known}
        end

      {:error, reason} ->
        {{:error, format_error(reason)}, known}
    end
  end

  defp find_or_create_brand(row, brands) do
    case value(row, "brand_code") do
      "" -> {:error, "Missing brand_code"}
      code when is_map_key(brands, code) -> {:ok, brands[code]}
      code -> Catalog.create_brand(code, value(row, "brand_name"))
    end
  end

  defp save_product(row, brand, products) do
    sku = value(row, "sku")

    with {:ok, price} <- parse_price(value(row, "price", "0")),
         {:ok, quantity} <- parse_integer(value(row, "quantity", "0"), "quantity") do
      Catalog.save_product(products[sku], %{
        brand_id: brand.id,
        name: value(row, "name"),
        sku: sku,
        price: price,
        quantity: quantity
      })
    end
  end

  defp format_error(%Ecto.Changeset{} = changeset), do: format_changeset_errors(changeset)
  defp format_error(reason) when is_binary(reason), do: reason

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
