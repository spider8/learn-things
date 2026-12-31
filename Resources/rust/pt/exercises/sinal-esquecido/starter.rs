// Faça compilar: a nova variante Bicycle precisa ser tratada em todo lugar.

enum Delivery {
    Motorbike,
    Car,
    Bicycle,
}

fn minutes_to_deliver(d: &Delivery) -> u32 {
    match d {
        Delivery::Motorbike => 30,
        Delivery::Car => 45,
    }
}

fn fee_in_cents(d: &Delivery) -> u32 {
    match d {
        Delivery::Motorbike => 800,
        Delivery::Car => 1_200,
    }
}

fn main() {
    let order = Delivery::Bicycle;
    println!("{} min, {} centavos", minutes_to_deliver(&order), fee_in_cents(&order));
}
