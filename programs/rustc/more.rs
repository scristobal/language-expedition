// Every value has one owner. Giving it to a function gives it away.
fn eat(cake: String) {
    println!("I ate the {cake}.");
}

fn main() {
    let cake = String::from("carrot cake");
    let second = cake.clone();

    eat(second);
    eat(cake);
}
