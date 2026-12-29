use std::ops::{Add, Mul};

#[derive(Debug, Clone, Copy, PartialEq)]
struct Dinheiro {
    centavos: i64,
}

// Escreva aqui o `Add` e o `Mul<i64>` de `Dinheiro`.

fn main() {
    let cafe = Dinheiro { centavos: 650 };
    let pao = Dinheiro { centavos: 420 };
    println!("{:?}", cafe * 2 + pao);
}
