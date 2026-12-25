@main def menu() =
  val choices =
    for
      drink <- List("tea", "coffee")
      snack <- List("cake", "toast")
      if drink != "coffee" || snack != "toast"
    yield s"$drink and $snack"

  choices.foreach(println)
