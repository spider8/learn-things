use super::*;

/// Soma as duas metades
#[test]
fn duas_metades() {
    assert_eq!(soma_em_duas(&[2, 4, 6, 8]), 20);
}

/// Tamanho ímpar: nenhum número fica de fora
#[test]
fn tamanho_impar() {
    assert_eq!(soma_em_duas(&[1, 2, 3, 4, 5]), 15);
}

/// Zero e um item
#[test]
fn zero_e_um() {
    assert_eq!(soma_em_duas(&[]), 0);
    assert_eq!(soma_em_duas(&[7]), 7);
}

/// O total não cabe num i32
#[test]
fn total_grande() {
    assert_eq!(soma_em_duas(&[i32::MAX, i32::MAX, 1]), 4294967295);
    assert_eq!(soma_em_duas(&[i32::MIN, i32::MIN]), -4294967296);
}
