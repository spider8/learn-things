use super::*;

/// Contar até 3 dá 3
#[test]
fn conta_ate_tres() {
    assert_eq!(contar_ate(3), 3);
}

/// Contar até 0 dá 0
#[test]
fn conta_ate_zero() {
    assert_eq!(contar_ate(0), 0);
}

/// Contar até 1000 dá 1000
#[test]
fn conta_ate_mil() {
    assert_eq!(contar_ate(1000), 1000);
}
