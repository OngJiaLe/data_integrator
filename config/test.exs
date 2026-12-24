import Config

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :data_integrator, DataIntegrator.Repo,
  username: "postgres",
  password: System.get_env("DB_PASSWORD", "postgres"),
  hostname: "localhost",
  database: "data_integrator_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :data_integrator, DataIntegratorWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "OmOupOs5+aSeDSKZ/iKsFw4eflwq2anD4PdxcBxR+xTe/hM6+xEhQ2/FdD65X3go",
  server: false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true

# Disable Oban queues and plugins in test, run jobs inline
config :data_integrator, Oban, testing: :inline
