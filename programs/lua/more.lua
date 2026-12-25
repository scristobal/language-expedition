-- Tables are lists, dictionaries and, with a metatable, objects.
local Animal = { sound = "nothing" }
Animal.__index = Animal

function Animal:speak()
  print(self.name .. " says " .. self.sound)
end

local cat = setmetatable({ name = "Tom", sound = "meow" }, Animal)
local fish = setmetatable({ name = "Bubbles" }, Animal)

cat:speak()
fish:speak()
