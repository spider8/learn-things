use std::ops::{Add, Mul};

#[derive(Debug, Clone, Copy, PartialEq)]
struct Money {
    cents: i64,
}

impl Add for Money {
    type Output = Money;

    fn add(self, other: Money) -> Money {
        Money { cents: self.cents + other.cents }
    }
}

impl Mul<i64> for Money {
    type Output = Money;

    fn mul(self, times: i64) -> Money {
        Money { cents: self.cents * times }
    }
}

fn main() {
    let coffee = Money { cents: 650 };
    let bread = Money { cents: 420 };
    println!("{:?}", coffee * 2 + bread);
}
