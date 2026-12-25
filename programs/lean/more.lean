def double (n : Nat) : Nat := n + n

-- Lean checks this for every number, before anything runs.
theorem double_is_twice (n : Nat) : double n = 2 * n := by
  unfold double
  omega

def main : IO Unit :=
  IO.println s!"Twice 21 is {double 21}."
