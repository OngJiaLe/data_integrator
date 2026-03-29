defmodule DataIntegratorWeb.PageController do
  use DataIntegratorWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
