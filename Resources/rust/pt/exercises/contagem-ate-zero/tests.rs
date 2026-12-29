use super::*;

/// De 3 até 0, com o zero
#[test]
fn conta_ate_zero() {
    assert_eq!(contar(3), vec![3, 2, 1, 0]);
}

/// Começando em 0, só o zero
#[test]
fn comeca_em_zero() {
    assert_eq!(contar(0), vec![0]);
}

/// Uma contagem longa tem um número a mais que o começo
#[test]
fn contagem_longa() {
    let numeros = contar(1000);
    assert_eq!(numeros.len(), 1001);
    assert_eq!(numeros[1000], 0);
}
