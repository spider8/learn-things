enum Delivery {
    Motorbike,
    Car,
    Bicycle,
}

// O _ esconde a bicicleta num valor que não é o dela.
fn minutes_to_deliver(d: &Delivery) -> u32 {
    match d {
        Delivery::Motorbike => 30,
        _ => 45,
    }
}

fn fee_in_cents(d: &Delivery) -> u32 {
    match d {
        Delivery::Motorbike => 800,
        _ => 1_200,
    }
}

fn main() {}
