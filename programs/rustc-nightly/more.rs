#![feature(pattern_types)]
use std::pat::pattern_type;

type Hour = pattern_type!(u32 is 0..=23);

fn show(hour: Hour) {
    // These types are so new that they can't be printed yet.
    let hour: u32 = unsafe { std::mem::transmute(hour) };
    println!("It is {hour} o'clock.");
}

fn main() {
    show(9);
}
