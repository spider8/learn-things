use super::*;

/// A área de 3 por 4 é 12
#[test]
fn area_tres_por_quatro() {
    assert_eq!(area_retangulo(3, 4), 12);
}

/// Um lado zero dá área zero
#[test]
fn area_com_lado_zero() {
    assert_eq!(area_retangulo(0, 9), 0);
}

/// O quadrado de −5 é 25
#[test]
fn quadrado_de_negativo() {
    assert_eq!(quadrado(-5), 25);
}

/// O quadrado de um milhão cabe num i64
#[test]
fn quadrado_grande() {
    assert_eq!(quadrado(1_000_000), 1_000_000_000_000);
}
