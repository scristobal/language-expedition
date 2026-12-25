module Main where

open import Agda.Builtin.IO
open import Agda.Builtin.String
open import Agda.Builtin.Unit

postulate print : String → IO ⊤
{-# COMPILE JS print = text => next => { console.log(text); next(0) } #-}

main : IO ⊤
main = print "Hello, world!"
