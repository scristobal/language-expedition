items = { "bread" => 3, "milk" => 2, "apples" => 4 }

items.each { |name, price| puts "#{name}: #{price}" }

puts "Total: #{items.values.sum}"
