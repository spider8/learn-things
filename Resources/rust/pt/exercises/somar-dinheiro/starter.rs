use std::ops::{Add, Mul};

#[derive(Debug, Clone, Copy, PartialEq)]
struct Money {
    cents: i64,
}

// Escreva aqui o `Add` e o `Mul<i64>` de `Money`.

fn main() {
    let coffee = Money { cents: 650 };
    let bread = Money { cents: 420 };
    println!("{:?}", coffee * 2 + bread);
}
