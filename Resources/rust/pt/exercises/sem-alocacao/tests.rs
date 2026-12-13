use super::*;

/// Acento ocupa dois bytes
#[test]
fn caso_1() {
    assert_eq!(largura("café:9:2"), 5);
}

/// Sem separador
#[test]
fn caso_2() {
    assert_eq!(largura("abc"), 3);
}

/// Começa pelo separador
#[test]
fn caso_3() {
    assert_eq!(largura(":abc"), 0);
}
