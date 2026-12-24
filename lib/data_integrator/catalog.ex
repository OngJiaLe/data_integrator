defmodule DataIntegrator.Catalog do
  @moduledoc """
  The Catalog context manages brands and products.
  """
  import Ecto.Query

  alias DataIntegrator.Repo
  alias DataIntegrator.Catalog.{Brand, Product}

  # ── Brands ──────────────────────────────────────────────

  @doc "List all brands ordered by name."
  def list_brands do
    Brand
    |> order_by(:name)
    |> Repo.all()
  end

  @doc "Get a single brand by ID, with products preloaded."
  def get_brand!(id) do
    Brand
    |> Repo.get!(id)
    |> Repo.preload(:products)
  end

  @doc "Get the brands with the given codes in one query, as a map of code to brand."
  def get_brands_by_code(codes) do
    Repo.all(from b in Brand, where: b.code in ^codes) |> Map.new(&{&1.code, &1})
  end

  @doc "Create a brand. If another import has just created the same code, returns that brand."
  def create_brand(code, name) do
    %Brand{}
    |> Brand.changeset(%{code: code, name: name})
    |> Repo.insert(on_conflict: {:replace, [:code]}, conflict_target: :code, returning: true)
  end

  # ── Products ────────────────────────────────────────────

  @doc "List all products with their brand preloaded, ordered by name."
  def list_products do
    Product
    |> preload(:brand)
    |> order_by(:name)
    |> Repo.all()
  end

  @doc "Get the products with the given SKUs in one query, as a map of SKU to product."
  def get_products_by_sku(skus) do
    Repo.all(from p in Product, where: p.sku in ^skus) |> Map.new(&{&1.sku, &1})
  end

  @doc """
  Update the given product, or create it when there isn't one.

  If another import has just created the same SKU, that product is updated instead.
  Returns `{:ok, product}` or `{:error, changeset}`.
  """
  def save_product(nil, attrs) do
    %Product{}
    |> Product.changeset(attrs)
    |> Repo.insert(
      on_conflict: {:replace, [:brand_id, :name, :price, :quantity, :updated_at]},
      conflict_target: :sku,
      returning: true
    )
  end

  def save_product(%Product{} = product, attrs) do
    product
    |> Product.changeset(attrs)
    |> Repo.update()
  end
end
