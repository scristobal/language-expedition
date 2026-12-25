case class Item(name: String, price: Int)

@main def shopping() =
  val items = List(Item("bread", 3), Item("milk", 2), Item("apples", 4))

  for item <- items do println(s"${item.name}: ${item.price}")

  println(s"Total: ${items.map(_.price).sum}")
