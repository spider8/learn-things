use super::*;

/// Com 30 minutos de forno, faltam 10
#[test]
fn ten_left() {
    assert_eq!(minutes_left(30), 10);
}

/// Recém-colocada, faltam os 40
#[test]
fn just_put_in() {
    assert_eq!(minutes_left(0), 40);
}

/// Passou do tempo: falta zero, sem estourar
#[test]
fn past_its_time() {
    assert_eq!(minutes_left(45), 0);
}

/// Uma camada leva 3 minutos de preparo
#[test]
fn one_layer() {
    assert_eq!(prep_time(1), 3);
}

/// Quatro camadas levam 12 minutos
#[test]
fn four_layers() {
    assert_eq!(prep_time(4), 12);
}

/// O total soma o preparo e o tempo de forno
#[test]
fn total() {
    assert_eq!(total_time(4, 30), 42);
    assert_eq!(total_time(1, 0), 3);
}
