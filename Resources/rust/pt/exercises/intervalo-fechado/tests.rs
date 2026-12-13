use super::*;

/// Inclui negativos e zero
#[test]
fn caso_1() {
    assert_eq!(pares(-2, 2), 3);
}

/// Um só número par
#[test]
fn caso_2() {
    assert_eq!(pares(8, 8), 1);
}

/// Intervalo invertido
#[test]
fn caso_3() {
    assert_eq!(pares(4, 2), 0);
}

/// Limite de i16
#[test]
fn caso_4() {
    assert_eq!(pares(32766, 32767), 1);
}
