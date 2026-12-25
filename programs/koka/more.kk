// The type says what a function does besides giving a result.
// "total" means nothing at all, and "console" means it prints.
fun double(n : int) : total int
  n * 2

fun greet(name : string) : console ()
  println("Hello, " ++ name)

fun main()
  greet("Ana")
  println(double(21).show)
