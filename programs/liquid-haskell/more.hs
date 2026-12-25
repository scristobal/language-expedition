{-# OPTIONS_GHC -fplugin=LiquidHaskell #-}
module Main where

{-@ share :: Int -> {guests:Int | guests > 0} -> Int @-}
share :: Int -> Int -> Int
share cake guests = cake `div` guests

main :: IO ()
main = print (share 12 4)
