datatype Item = Item(name: string, price: int)

method Main() {
  var items := [Item("bread", 3), Item("milk", 2), Item("apples", 4)];
  var total := 0;

  for i := 0 to |items| {
    print items[i].name, ": ", items[i].price, "\n";
    total := total + items[i].price;
  }

  print "Total: ", total, "\n";
}
