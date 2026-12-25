module Main where

open import Agda.Builtin.IO
open import Agda.Builtin.Nat
open import Agda.Builtin.String
open import Agda.Builtin.Unit

postulate print : String → IO ⊤
{-# COMPILE JS print = text => next => { console.log(text); next(0) } #-}

-- A list that knows its length, and a place that is always inside it.
data Vec (A : Set) : Nat → Set where
  []  : Vec A 0
  _∷_ : ∀ {n} → A → Vec A n → Vec A (suc n)
infixr 5 _∷_

data Place : Nat → Set where
  first : ∀ {n} → Place (suc n)
  next  : ∀ {n} → Place n → Place (suc n)

_at_ : ∀ {A n} → Vec A n → Place n → A
(x ∷ _)  at first  = x
(_ ∷ xs) at next i = xs at i

shelf : Vec String 2
shelf = "tea" ∷ "jam" ∷ []

main : IO ⊤
main = print (shelf at next first)
