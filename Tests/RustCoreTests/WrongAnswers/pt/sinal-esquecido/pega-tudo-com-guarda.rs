enum Delivery {
    Motorbike,
    Car,
    Bicycle,
}

fn minutes_to_deliver(d: &Delivery) -> u32 {
    match d {
        Delivery::Motorbike => 30,
        Delivery::Car => 45,
        Delivery::Bicycle => 50,
    }
}

fn fee_in_cents(d: &Delivery) -> u32 {
    match d {
        Delivery::Motorbike => 800,
        Delivery::Car => 1_200,
        other if matches!(other, Delivery::Bicycle) => 500,
        _other => 0,
    }
}

fn main() {
    let order = Delivery::Bicycle;
    println!("{} min, {} centavos", minutes_to_deliver(&order), fee_in_cents(&order));
}
