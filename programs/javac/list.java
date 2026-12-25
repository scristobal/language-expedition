record Item(String name, int price) {}

void main() {
    var items = List.of(new Item("bread", 3), new Item("milk", 2), new Item("apples", 4));
    var total = 0;

    for (var item : items) {
        IO.println(item.name() + ": " + item.price());
        total += item.price();
    }

    IO.println("Total: " + total);
}
