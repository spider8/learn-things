use super::*;

/// Uma vez: ganha um ponto de exclamação
#[test]
fn uma_vez() {
    assert_eq!(enfatizar(String::from("ei")), "ei!");
}

/// Duas vezes: ganha dois
#[test]
fn duas_vezes() {
    assert_eq!(enfatizar_duas_vezes(String::from("uau")), "uau!!");
}

/// Texto vazio vira só os dois pontos
#[test]
fn vazio() {
    assert_eq!(enfatizar_duas_vezes(String::new()), "!!");
}
