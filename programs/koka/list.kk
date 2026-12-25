struct item
  name : string
  price : int

val items = [Item("bread", 3), Item("milk", 2), Item("apples", 4)]

fun main()
  items.foreach fn(i)
    println(i.name ++ ": " ++ i.price.show)
  println("Total: " ++ items.map(fn(i) i.price).sum.show)
