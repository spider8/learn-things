use super::*;

/// Com 30 minutos de forno, faltam 10
#[test]
fn faltam_dez() {
    assert_eq!(minutos_restantes(30), 10);
}

/// Recém-colocada, faltam os 40
#[test]
fn recem_colocada() {
    assert_eq!(minutos_restantes(0), 40);
}

/// Passou do tempo: falta zero, sem estourar
#[test]
fn passou_do_tempo() {
    assert_eq!(minutos_restantes(45), 0);
}

/// Uma camada leva 3 minutos de preparo
#[test]
fn uma_camada() {
    assert_eq!(tempo_de_preparo(1), 3);
}

/// Quatro camadas levam 12 minutos
#[test]
fn quatro_camadas() {
    assert_eq!(tempo_de_preparo(4), 12);
}

/// O total soma o preparo e o tempo de forno
#[test]
fn total() {
    assert_eq!(tempo_total(4, 30), 42);
    assert_eq!(tempo_total(1, 0), 3);
}
