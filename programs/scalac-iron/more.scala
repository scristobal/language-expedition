import io.github.iltotore.iron.*
import io.github.iltotore.iron.constraint.numeric.*

type Age = Int :| (GreaterEqual[0] & LessEqual[150])

val ana: Age = 30

@main def birthday() = println(s"Ana is $ana.")
