enum Delivery {
    Motorbike,
    Car,
    Bicycle,
}

use Delivery::*;

fn minutes_to_deliver(d: &Delivery) -> u32 {
    match d {
        Motorbike => 30,
        Car => 45,
        Bicycle => 50,
    }
}

fn fee_in_cents(d: &Delivery) -> u32 {
    match d {
        Motorbike => 800,
        Car => 1_200,
        Bicycle => 500,
    }
}

fn main() {
    let order = Bicycle;
    println!(
        "{} min, {} centavos",
        minutes_to_deliver(&order),
        fee_in_cents(&order)
    );
}
