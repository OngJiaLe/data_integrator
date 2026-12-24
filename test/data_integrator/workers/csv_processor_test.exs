defmodule DataIntegrator.Workers.CsvProcessorTest do
  use DataIntegrator.DataCase, async: true

  alias DataIntegrator.{Catalog, Ingestion}
  alias DataIntegrator.Workers.CsvProcessor

  @header "brand_code,brand_name,sku,name,price,quantity"

  @tag :tmp_dir
  test "looks up brands and products once per file, not once per row", %{tmp_dir: dir} do
    rows = for n <- 1..50, do: "B#{rem(n, 5)},Brand,SKU-#{n},Product #{n},10.00,#{n}"

    {first, selects} = count_selects(fn -> import_csv(dir, rows) end)
    assert first.successful_rows == 50
    assert selects == %{"brands" => 1, "products" => 1}

    # Importing the same file again finds every product instead of creating it.
    {second, selects} = count_selects(fn -> import_csv(dir, rows) end)
    assert second.successful_rows == 50
    assert selects == %{"brands" => 1, "products" => 1}
    assert length(Catalog.list_products()) == 50
    assert length(Catalog.list_brands()) == 5
  end

  @tag :tmp_dir
  test "updates known products, including one repeated within the file", %{tmp_dir: dir} do
    import_csv(dir, ["KOPI,Kopi,K-1,House Blend,30.00,5"])

    upload =
      import_csv(dir, [
        "KOPI,Kopi,K-1,House Blend,32.90,10",
        "KOPI,Kopi,K-2,Dark Roast,34.90,1",
        "KOPI,Kopi,K-2,Dark Roast,34.90,2"
      ])

    assert {upload.successful_rows, upload.failed_rows} == {3, 0}
    assert [dark, house] = Catalog.list_products()
    assert {dark.sku, dark.quantity} == {"K-2", 2}
    assert {house.sku, house.quantity} == {"K-1", 10}
    assert Money.equal?(house.price, Money.new(:MYR, "32.90"))
  end

  @tag :tmp_dir
  test "logs bad rows and still imports the rest", %{tmp_dir: dir} do
    upload =
      import_csv(dir, [
        "KOPI,Kopi,K-1,House Blend,abc,5",
        ",Unknown,U-1,Mystery,10.00,5",
        "KOPI,Kopi,,No SKU,10.00,5",
        "KOPI,Kopi,K-2,Dark Roast,34.90,1"
      ])

    assert {upload.status, upload.successful_rows, upload.failed_rows} == {:completed, 1, 3}

    assert ["Invalid price: abc", "Missing brand_code", "sku: can't be blank", nil] =
             upload.id |> Ingestion.get_logs_for_upload() |> Enum.map(& &1.error_message)
  end

  test "two imports creating the same brand or product end up with one of each" do
    {:ok, brand} = Catalog.create_brand("KOPI", "Kopi")
    assert {:ok, same} = Catalog.create_brand("KOPI", "Another name")
    assert {same.id, same.name} == {brand.id, "Kopi"}

    attrs = %{
      brand_id: brand.id,
      name: "Blend",
      sku: "K-1",
      price: Money.new(:MYR, 1),
      quantity: 1
    }

    {:ok, product} = Catalog.save_product(nil, attrs)
    assert {:ok, saved} = Catalog.save_product(nil, %{attrs | quantity: 9})
    assert {saved.id, saved.quantity} == {product.id, 9}
    assert [%{quantity: 9}] = Catalog.list_products()
  end

  defp import_csv(dir, rows) do
    path = Path.join(dir, "#{System.unique_integer([:positive])}.csv")
    File.write!(path, Enum.join([@header | rows], "\n") <> "\n")

    {:ok, upload} =
      Ingestion.create_upload(%{
        filename: Path.basename(path),
        original_filename: "products.csv",
        file_path: path,
        file_size: File.stat!(path).size
      })

    assert :ok = CsvProcessor.perform(%Oban.Job{args: %{"upload_id" => upload.id}})
    Ingestion.get_upload!(upload.id)
  end

  # Counts SELECTs on brands and products made by this process, leaving out get_upload!'s preload.
  defp count_selects(fun) do
    test = self()
    id = {__MODULE__, make_ref()}

    :telemetry.attach(
      id,
      [:data_integrator, :repo, :query],
      fn _event, _measurements, meta, _config ->
        if self() == test and String.starts_with?(meta.query, "SELECT") and
             meta.source in ["brands", "products"] and
             not String.contains?(meta.query, ~s("id" = ANY)),
           do: send(test, {:select, meta.source})
      end,
      nil
    )

    result = fun.()
    :telemetry.detach(id)
    {result, collect(%{})}
  end

  defp collect(counts) do
    receive do
      {:select, source} -> collect(Map.update(counts, source, 1, &(&1 + 1)))
    after
      0 -> counts
    end
  end
end
