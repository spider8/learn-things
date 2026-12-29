use std::ops::{Add, Mul};

#[derive(Debug, Clone, Copy, PartialEq)]
struct Dinheiro {
    centavos: i64,
}

impl Add for Dinheiro {
    type Output = Dinheiro;

    fn add(self, outro: Dinheiro) -> Dinheiro {
        Dinheiro { centavos: self.centavos + outro.centavos }
    }
}

impl Mul<i64> for Dinheiro {
    type Output = Dinheiro;

    fn mul(self, vezes: i64) -> Dinheiro {
        Dinheiro { centavos: self.centavos * vezes }
    }
}

fn main() {
    let cafe = Dinheiro { centavos: 650 };
    let pao = Dinheiro { centavos: 420 };
    println!("{:?}", cafe * 2 + pao);
}
