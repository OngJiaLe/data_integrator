defmodule DataIntegrator.Repo do
  use Ecto.Repo,
    otp_app: :data_integrator,
    adapter: Ecto.Adapters.Postgres
end
