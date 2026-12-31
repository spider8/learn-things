use super::*;

/// De 3 até 0, com o zero
#[test]
fn counts_to_zero() {
    assert_eq!(count_down(3), vec![3, 2, 1, 0]);
}

/// Começando em 0, só o zero
#[test]
fn starts_at_zero() {
    assert_eq!(count_down(0), vec![0]);
}

/// Uma contagem longa tem um número a mais que o começo
#[test]
fn long_count() {
    let numbers = count_down(1000);
    assert_eq!(numbers.len(), 1001);
    assert_eq!(numbers[1000], 0);
}
