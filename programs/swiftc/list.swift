struct Item {
    let name: String
    let price: Int
}

let items = [
    Item(name: "bread", price: 3),
    Item(name: "milk", price: 2),
    Item(name: "apples", price: 4),
]

for item in items {
    print("\(item.name): \(item.price)")
}

let total = items.reduce(0) { $0 + $1.price }
print("Total: \(total)")
