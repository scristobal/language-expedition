data Item = Item { name :: String, price :: Int }

items :: [Item]
items = [Item "bread" 3, Item "milk" 2, Item "apples" 4]

main :: IO ()
main = do
  mapM_ (\item -> putStrLn (name item ++ ": " ++ show (price item))) items
  putStrLn ("Total: " ++ show (sum (map price items)))
