use super::*;

/// 1 de 3 é 33%
#[test]
fn one_third() {
    assert_eq!(percentage(1, 3), 33);
}

/// 2 de 3 arredonda para 67%
#[test]
fn two_thirds_rounds_up() {
    assert_eq!(percentage(2, 3), 67);
}

/// O todo é 100%
#[test]
fn the_whole() {
    assert_eq!(percentage(5, 5), 100);
}

/// Nada é 0%
#[test]
fn nothing() {
    assert_eq!(percentage(0, 8), 0);
}

/// Total zero dá 0, sem dividir por zero
#[test]
fn zero_total() {
    assert_eq!(percentage(3, 0), 0);
}

/// Números grandes não estouram
#[test]
fn large_numbers() {
    assert_eq!(percentage(3_000_000_000, 4_000_000_000), 75);
}

/// Na metade exata, arredonda para cima
#[test]
fn half_rounds_up() {
    assert_eq!(percentage(29, 200), 15);
    assert_eq!(percentage(57, 200), 29);
    assert_eq!(percentage(1, 8), 13);
}
