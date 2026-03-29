defmodule DataIntegrator.Repo.Migrations.CreateBrands do
  use Ecto.Migration

  def change do
    create table(:brands) do
      add :code, :string, null: false
      add :name, :string, null: false

      timestamps()
    end

    create unique_index(:brands, [:code])
  end
end
