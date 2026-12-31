use super::*;

/// Soma as duas metades
#[test]
fn both_halves() {
    assert_eq!(sum_in_two(&[2, 4, 6, 8]), 20);
}

/// Tamanho ímpar: nenhum número fica de fora
#[test]
fn odd_length() {
    assert_eq!(sum_in_two(&[1, 2, 3, 4, 5]), 15);
}

/// Zero e um item
#[test]
fn zero_and_one() {
    assert_eq!(sum_in_two(&[]), 0);
    assert_eq!(sum_in_two(&[7]), 7);
}

/// O total não cabe num i32
#[test]
fn large_total() {
    assert_eq!(sum_in_two(&[i32::MAX, i32::MAX, 1]), 4294967295);
    assert_eq!(sum_in_two(&[i32::MIN, i32::MIN]), -4294967296);
}
