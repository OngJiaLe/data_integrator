# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :data_integrator,
  ecto_repos: [DataIntegrator.Repo],
  generators: [timestamp_type: :utc_datetime]

# Configure the endpoint
config :data_integrator, DataIntegratorWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: DataIntegratorWeb.ErrorHTML, json: DataIntegratorWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: DataIntegrator.PubSub,
  live_view: [signing_salt: "zwfrooKU"]

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  data_integrator: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.1.12",
  data_integrator: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Configure Oban for background job processing
config :data_integrator, Oban,
  repo: DataIntegrator.Repo,
  engine: Oban.Engines.Basic,
  queues: [csv_processing: 5],
  plugins: [{Oban.Plugins.Pruner, max_age: 86_400 * 7}]

# Configure ex_money
config :ex_money,
  default_cldr_backend: DataIntegrator.Cldr,
  auto_start_exchange_rate_service: false

config :phoenix_live_view, :colocated_js, disable_symlink_warning: true

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
