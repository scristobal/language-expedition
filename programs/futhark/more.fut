-- Both lists have length n. A graphics card can do all of this at once.
def dot [n] (xs: [n]f64) (ys: [n]f64) : f64 =
  f64.sum (map2 (*) xs ys)

def main = dot [1, 2, 3] [4, 5, 6]
