defmodule DataIntegratorWeb.ProductsLive do
  @moduledoc """
  LiveView for browsing imported products grouped by brand.
  """
  use DataIntegratorWeb, :live_view

  alias DataIntegrator.Catalog

  @impl true
  def mount(_params, _session, socket) do
    products = Catalog.list_products()
    brands = Catalog.list_brands()

    {:ok,
     socket
     |> assign(:products, products)
     |> assign(:brands, brands)
     |> assign(:search, "")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-6xl mx-auto py-8 px-4">
      <div class="flex items-center justify-between mb-8">
        <div>
          <h1 class="text-3xl font-bold text-base-content">Products</h1>
          <p class="text-base-content/60 mt-1">
            <%= length(@products) %> products across <%= length(@brands) %> brands
          </p>
        </div>
        <.link navigate={~p"/"} class="btn btn-outline btn-sm">
          ← Upload Dashboard
        </.link>
      </div>

      <%!-- Search --%>
      <div class="mb-6">
        <form phx-change="search" class="flex gap-2">
          <input
            type="text"
            name="query"
            value={@search}
            placeholder="Search products by name, SKU, or brand..."
            class="input input-bordered w-full"
            phx-debounce="300"
          />
        </form>
      </div>

      <%!-- Stats Cards --%>
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4 mb-8">
        <div class="stat bg-base-200 rounded-xl shadow">
          <div class="stat-title">Total Products</div>
          <div class="stat-value text-primary"><%= length(@products) %></div>
        </div>
        <div class="stat bg-base-200 rounded-xl shadow">
          <div class="stat-title">Brands</div>
          <div class="stat-value text-secondary"><%= length(@brands) %></div>
        </div>
        <div class="stat bg-base-200 rounded-xl shadow">
          <div class="stat-title">Total Inventory</div>
          <div class="stat-value text-accent"><%= total_quantity(@products) %></div>
        </div>
      </div>

      <%!-- Products Table --%>
      <div class="card bg-base-200 shadow-lg">
        <div class="card-body">
          <%= if filtered_products(@products, @search) == [] do %>
            <div class="text-center py-12 text-base-content/40">
              <p class="text-lg">No products found</p>
              <%= if @search != "" do %>
                <p class="text-sm">Try a different search term</p>
              <% else %>
                <p class="text-sm">Upload a CSV file to import products</p>
              <% end %>
            </div>
          <% else %>
            <div class="overflow-x-auto">
              <table class="table table-zebra">
                <thead>
                  <tr>
                    <th>Brand</th>
                    <th>Product Name</th>
                    <th>SKU</th>
                    <th class="text-right">Price (MYR)</th>
                    <th class="text-right">Quantity</th>
                  </tr>
                </thead>
                <tbody>
                  <%= for product <- filtered_products(@products, @search) do %>
                    <tr class="hover">
                      <td>
                        <span class="badge badge-outline badge-sm"><%= product.brand.name %></span>
                      </td>
                      <td class="font-medium"><%= product.name %></td>
                      <td class="font-mono text-sm text-base-content/70"><%= product.sku %></td>
                      <td class="text-right font-mono"><%= format_money(product.price) %></td>
                      <td class="text-right"><%= product.quantity %></td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply, assign(socket, search: query)}
  end

  # ── Helpers ─────────────────────────────────────────────

  defp filtered_products(products, ""), do: products

  defp filtered_products(products, search) do
    query = String.downcase(search)

    Enum.filter(products, fn p ->
      String.contains?(String.downcase(p.name), query) ||
        String.contains?(String.downcase(p.sku), query) ||
        String.contains?(String.downcase(p.brand.name), query)
    end)
  end

  defp total_quantity(products) do
    Enum.reduce(products, 0, fn p, acc -> acc + (p.quantity || 0) end)
  end

  defp format_money(%Money{} = money) do
    Money.to_string!(money, fractional_digits: 2, no_currency_symbol: true)
  end

  defp format_money(_), do: "—"
end
