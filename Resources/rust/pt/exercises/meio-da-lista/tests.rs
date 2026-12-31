use super::*;

/// Soma todos os itens
#[test]
fn sums_everything() {
    assert_eq!(sum(&[3, 7, 9, 4, 10]), 33);
}

/// A soma de uma slice vazia é zero
#[test]
fn empty_sum() {
    assert_eq!(sum(&[]), 0);
}

/// Tira o primeiro e o último
#[test]
fn drops_the_ends() {
    assert_eq!(without_ends(&[3, 7, 9, 4, 10]), &[7, 9, 4]);
}

/// Com dois itens ou menos, não sobra nada
#[test]
fn short_ones() {
    assert_eq!(without_ends(&[1, 2]), &[] as &[i32]);
    assert_eq!(without_ends(&[5]), &[] as &[i32]);
    assert_eq!(without_ends(&[]), &[] as &[i32]);
}

/// Funciona com um Vec e com um trecho
#[test]
fn with_vec() {
    let list = vec![1, 2, 3, 4];
    assert_eq!(sum(without_ends(&list)), 5);
    assert_eq!(sum(&list[2..]), 7);
}

/// Com três itens, sobra o do meio
#[test]
fn three_items() {
    assert_eq!(without_ends(&[1, 2, 3]), &[2]);
}
