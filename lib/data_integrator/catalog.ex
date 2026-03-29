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

  @doc """
  Find a brand by code or create it if it doesn't exist.
  Returns `{:ok, brand}` or `{:error, changeset}`.
  """
  def find_or_create_brand(code, name) do
    case Repo.get_by(Brand, code: code) do
      nil ->
        %Brand{}
        |> Brand.changeset(%{code: code, name: name})
        |> Repo.insert()

      brand ->
        {:ok, brand}
    end
  end

  # ── Products ────────────────────────────────────────────

  @doc "List all products with their brand preloaded, ordered by name."
  def list_products do
    Product
    |> preload(:brand)
    |> order_by(:name)
    |> Repo.all()
  end

  @doc "Get a single product by SKU."
  def get_product_by_sku(sku) do
    Repo.get_by(Product, sku: sku)
  end

  @doc "Create a new product."
  def create_product(attrs) do
    %Product{}
    |> Product.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Insert a product or update it if the SKU already exists.
  Returns `{:ok, product}` or `{:error, changeset}`.
  """
  def upsert_product(attrs) do
    case get_product_by_sku(attrs[:sku] || attrs["sku"]) do
      nil ->
        create_product(attrs)

      existing ->
        existing
        |> Product.changeset(attrs)
        |> Repo.update()
    end
  end
end
