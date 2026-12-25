module Main

import Data.List

record Item where
  constructor MkItem
  name : String
  price : Nat

items : List Item
items = [MkItem "bread" 3, MkItem "milk" 2, MkItem "apples" 4]

line : Item -> String
line item = item.name ++ ": " ++ show item.price

main : IO ()
main = do
  traverse_ (putStrLn . line) items
  putStrLn ("Total: " ++ show (sum (map price items)))
