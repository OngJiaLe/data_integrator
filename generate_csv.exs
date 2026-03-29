brands = [
  {"APPLE", "Apple"},
  {"SAMSUNG", "Samsung"},
  {"SONY", "Sony"},
  {"DELL", "Dell"},
  {"HP", "HP"},
  {"LENOVO", "Lenovo"},
  {"ASUS", "Asus"},
  {"ACER", "Acer"},
  {"MICROSOFT", "Microsoft"},
  {"GOOGLE", "Google"}
]

product_types = [
  "Smartphone", "Laptop", "Tablet", "Monitor", "Keyboard", "Mouse", "Headphones", "Smartwatch", "Camera", "Printer"
]

header = "brand_code,brand_name,name,sku,price,quantity\n"

rows = Enum.map(1..1000, fn i ->
  {code, name} = Enum.random(brands)
  type = Enum.random(product_types)
  sku = "#{code}-#{type |> String.upcase() |> String.slice(0..2)}-#{i}"
  product_name = "#{name} #{type} Gen #{Enum.random(1..5)}"
  price = :erlang.float_to_binary(Enum.random(100..10000) / 1.0, [decimals: 2])
  quantity = Enum.random(1..100)
  
  "#{code},#{name},#{product_name},#{sku},#{price},#{quantity}"
end)

File.write!("sample3.csv", [header | Enum.join(rows, "\n")])
IO.puts("Successfully generated sample3.csv with 1000 records.")
