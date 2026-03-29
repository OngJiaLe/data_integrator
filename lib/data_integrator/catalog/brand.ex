defmodule DataIntegrator.Catalog.Brand do
  @moduledoc """
  Schema for product brands.

  Each brand has a unique `code` (e.g. "APPLE") used for CSV matching,
  and a human-readable `name` (e.g. "Apple").
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias DataIntegrator.Catalog.Product

  schema "brands" do
    field :code, :string
    field :name, :string

    has_many :products, Product

    timestamps()
  end

  @doc false
  def changeset(brand, attrs) do
    brand
    |> cast(attrs, [:code, :name])
    |> validate_required([:code, :name])
    |> unique_constraint(:code)
  end
end
