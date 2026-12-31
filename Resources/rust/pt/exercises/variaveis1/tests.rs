use super::*;

/// Contar até 3 dá 3
#[test]
fn counts_to_three() {
    assert_eq!(count_to(3), 3);
}

/// Contar até 0 dá 0
#[test]
fn counts_to_zero() {
    assert_eq!(count_to(0), 0);
}

/// Contar até 1000 dá 1000
#[test]
fn counts_to_a_thousand() {
    assert_eq!(count_to(1000), 1000);
}
