defmodule DataIntegrator.Cldr do
  @moduledoc """
  CLDR backend for ex_money currency formatting.
  """
  use Cldr,
    locales: ["en", "ms"],
    default_locale: "en",
    providers: [Cldr.Number, Money]
end
