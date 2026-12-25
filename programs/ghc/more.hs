-- All the prime numbers. Haskell only works out the ones you use.
primes :: [Int]
primes = sieve [2 ..]
  where
    sieve (p : rest) = p : sieve [n | n <- rest, n `mod` p /= 0]

main :: IO ()
main = print (take 10 primes)
