defmodule DataIntegratorWeb.PageControllerTest do
  use DataIntegratorWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "Upload CSV files to import product data"
  end
end
