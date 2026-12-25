require "json"
require "set"
Item = Struct.new(:name, :price)
puts JSON.generate([1, "two"]), [Item.new("bread", 3)].map(&:name).inspect, format("%.2f", 1.5)
begin
  1 / 0
rescue ZeroDivisionError => e
  warn e.full_message
end
