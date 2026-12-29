use std::ops::{Add, Mul};

#[derive(Debug, Clone, Copy, PartialEq)]
struct Money {
    cents: i64,
}

// Write the `Add` and the `Mul<i64>` of `Money` here.

fn main() {
    let coffee = Money { cents: 650 };
    let bread = Money { cents: 420 };
    println!("{:?}", coffee * 2 + bread);
}
