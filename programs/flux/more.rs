// The signature says more than Rust can: n has to be above zero.
#[flux::sig(fn(n: i32{n > 0}) -> i32{v: v >= 0})]
fn before(n: i32) -> i32 {
    n - 1
}

fn main() {
    println!("{}", before(3));
}
