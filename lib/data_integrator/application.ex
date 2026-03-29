defmodule DataIntegrator.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      DataIntegratorWeb.Telemetry,
      DataIntegrator.Repo,
      {DNSCluster, query: Application.get_env(:data_integrator, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: DataIntegrator.PubSub},
      {Oban, Application.fetch_env!(:data_integrator, Oban)},
      # Start to serve requests, typically the last entry
      DataIntegratorWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: DataIntegrator.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    DataIntegratorWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
