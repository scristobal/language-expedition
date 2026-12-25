module Main

import Data.Vect

-- The length is part of the type.
shelf : Vect 2 String
shelf = ["tea", "jam"]

main : IO ()
main = putStrLn (index 1 shelf)
