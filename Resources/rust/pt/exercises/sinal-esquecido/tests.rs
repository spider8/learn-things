use super::*;

/// A bicicleta leva 50 minutos e cobra 5 reais
#[test]
fn bicycle() {
    assert_eq!(minutes_to_deliver(&Delivery::Bicycle), 50);
    assert_eq!(fee_in_cents(&Delivery::Bicycle), 500);
}

/// Moto e carro continuam como estavam
#[test]
fn others() {
    assert_eq!(minutes_to_deliver(&Delivery::Motorbike), 30);
    assert_eq!(fee_in_cents(&Delivery::Car), 1_200);
    assert_eq!(minutes_to_deliver(&Delivery::Car), 45);
    assert_eq!(fee_in_cents(&Delivery::Motorbike), 800);
}
