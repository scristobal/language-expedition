module Main where

open import Agda.Builtin.IO
open import Agda.Builtin.List
open import Agda.Builtin.Nat
open import Agda.Builtin.String
open import Agda.Builtin.Unit

postulate print : String → IO ⊤
{-# COMPILE JS print = text => next => { console.log(text); next(0) } #-}

_++_ = primStringAppend
infixr 5 _++_

record Item : Set where
  constructor _costs_
  field
    name  : String
    price : Nat
open Item

items : List Item
items = ("bread" costs 3) ∷ ("milk" costs 2) ∷ ("apples" costs 4) ∷ []

receipt : List Item → Nat → String
receipt []            total = "Total: " ++ primShowNat total
receipt (item ∷ rest) total =
  name item ++ ": " ++ primShowNat (price item) ++ "\n" ++ receipt rest (total + price item)

main : IO ⊤
main = print (receipt items 0)
