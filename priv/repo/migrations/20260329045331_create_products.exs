defmodule DataIntegrator.Repo.Migrations.CreateProducts do
  use Ecto.Migration

  def change do
    create table(:products) do
      add :brand_id, references(:brands, on_delete: :restrict), null: false
      add :name, :string, null: false
      add :sku, :string, null: false
      add :price, :money_with_currency, null: false
      add :quantity, :integer, default: 0

      timestamps()
    end

    create unique_index(:products, [:sku])
    create index(:products, [:brand_id])
  end
end
