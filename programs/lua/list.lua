local items = {
  { name = "bread", price = 3 },
  { name = "milk", price = 2 },
  { name = "apples", price = 4 },
}
local total = 0

for _, item in ipairs(items) do
  print(item.name .. ": " .. item.price)
  total = total + item.price
end

print("Total: " .. total)
