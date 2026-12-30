use super::*;

/// A bicicleta leva 50 minutos e cobra 5 reais
#[test]
fn bicicleta() {
    assert_eq!(prazo_em_minutos(&Entrega::Bicicleta), 50);
    assert_eq!(taxa_em_centavos(&Entrega::Bicicleta), 500);
}

/// Moto e carro continuam como estavam
#[test]
fn outras() {
    assert_eq!(prazo_em_minutos(&Entrega::Moto), 30);
    assert_eq!(taxa_em_centavos(&Entrega::Carro), 1_200);
    assert_eq!(prazo_em_minutos(&Entrega::Carro), 45);
    assert_eq!(taxa_em_centavos(&Entrega::Moto), 800);
}
