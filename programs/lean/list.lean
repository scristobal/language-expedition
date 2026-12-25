structure Item where
  name : String
  price : Nat

def items : List Item := [⟨"bread", 3⟩, ⟨"milk", 2⟩, ⟨"apples", 4⟩]

def main : IO Unit := do
  let mut total := 0
  for item in items do
    IO.println s!"{item.name}: {item.price}"
    total := total + item.price
  IO.println s!"Total: {total}"
