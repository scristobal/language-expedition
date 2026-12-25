def twice
  yield
  yield
end

twice { puts "Knock" }

3.downto(1) { |n| puts n }

# Even built-in classes can learn something new.
class Integer
  def eggs = "#{self} eggs"
end

puts 12.eggs
