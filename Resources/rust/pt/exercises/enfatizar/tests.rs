use super::*;

/// Uma vez: ganha um ponto de exclamação
#[test]
fn once() {
    assert_eq!(emphasize(String::from("ei")), "ei!");
}

/// Duas vezes: ganha dois
#[test]
fn twice() {
    assert_eq!(emphasize_twice(String::from("uau")), "uau!!");
}

/// Texto vazio vira só os dois pontos
#[test]
fn empty() {
    assert_eq!(emphasize_twice(String::new()), "!!");
}
