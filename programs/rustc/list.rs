struct Item {
    name: &'static str,
    price: u32,
}

fn main() {
    let items = [
        Item { name: "bread", price: 3 },
        Item { name: "milk", price: 2 },
        Item { name: "apples", price: 4 },
    ];

    for item in &items {
        println!("{}: {}", item.name, item.price);
    }

    let total: u32 = items.iter().map(|item| item.price).sum();
    println!("Total: {total}");
}
