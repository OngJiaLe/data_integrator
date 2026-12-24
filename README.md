# Data Integrator

Upload a CSV of products and watch the import run. Each row creates or updates a product, and every row gets a log entry, so one bad price doesn't stop the rest of the file.

![Upload history: one file with 3 rows imported and 2 failed, another with all 8 imported](docs/upload.png)

## Features

- **Live progress.** The upload page updates by itself as a file moves from pending to processing to completed.
- **A log for every row.** Open an upload's logs to see which rows failed and why, such as `Invalid price: abc` or `Missing brand_code`.
- **Safe to upload again.** Products are matched by SKU, so a repeated row updates the product instead of duplicating it.
- **Brands created for you.** A brand code that isn't known yet becomes a new brand.
- **Product list.** Search by name, SKU or brand, with totals for products, brands and stock.

![Product list with 10 products across 3 brands](docs/products.png)

## How it works

1. The upload page saves the CSV and adds a background job.
2. An [Oban](https://hexdocs.pm/oban) worker reads the file and handles each row on its own: find or create the brand, then create or update the product.
3. Each row's result is saved as a log entry, along with the original data.
4. The page is told about status changes through Phoenix PubSub.

Built with Elixir, Phoenix LiveView, Oban and PostgreSQL. Prices are stored in Malaysian ringgit (MYR).

## CSV format

The first row must be the column names. Files can be up to 10 MB.

| Column | Required | Notes |
| --- | --- | --- |
| `brand_code` | Yes | Identifies the brand |
| `brand_name` | For a new brand | Used when the brand is created |
| `sku` | Yes | Identifies the product |
| `name` | Yes | Product name |
| `price` | No | A plain number, such as `32.90`. 0 if the column is missing |
| `quantity` | No | A whole number, 0 or more. 0 if the column is missing |

Try [docs/sample.csv](docs/sample.csv): three of its rows import and two fail on purpose.

## Run it locally

You need Elixir 1.15 or later and PostgreSQL.

1. If your PostgreSQL password is not `postgres`, set it in your shell: `export DB_PASSWORD=yourpassword`. The username is `postgres`; change it in `config/dev.exs` if yours differs.
2. Install dependencies and create the database: `mix setup`
3. Start the app: `mix phx.server`
4. Open http://localhost:4000
