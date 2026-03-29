defmodule DataIntegrator.Catalog.Product do
  @moduledoc """
  Schema for products belonging to a brand.

  Price is stored using Money.Ecto.Composite.Type which stores both
  the amount and currency (MYR) in a single Postgres composite column.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias DataIntegrator.Catalog.Brand

  schema "products" do
    belongs_to :brand, Brand

    field :name, :string
    field :sku, :string
    field :price, Money.Ecto.Composite.Type
    field :quantity, :integer, default: 0

    timestamps()
  end

  @doc false
  def changeset(product, attrs) do
    product
    |> cast(attrs, [:brand_id, :name, :sku, :price, :quantity])
    |> validate_required([:brand_id, :name, :sku, :price])
    |> validate_number(:quantity, greater_than_or_equal_to: 0)
    |> unique_constraint(:sku)
    |> foreign_key_constraint(:brand_id)
  end
end
