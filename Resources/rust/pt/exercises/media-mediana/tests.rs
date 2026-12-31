use super::*;

/// A média de três notas
#[test]
fn simple_mean() {
    assert_eq!(mean(&[7.0, 8.0, 9.0]), Some(8.0));
}

/// Sem valores, sem média
#[test]
fn empty_mean() {
    assert_eq!(mean(&[]), None);
}

/// Com quantidade ímpar, a mediana é o do meio depois de ordenar
#[test]
fn odd_median() {
    assert_eq!(median(&[9, 1, 5]), Some(5.0));
}

/// Com quantidade par, é a média dos dois do meio
#[test]
fn even_median() {
    assert_eq!(median(&[5, 1, 4, 2]), Some(3.0));
    assert_eq!(median(&[1, 2]), Some(1.5));
}

/// Sem valores, sem mediana
#[test]
fn empty_median() {
    assert_eq!(median(&[]), None);
}

/// A lista original não muda de ordem
#[test]
fn does_not_sort_the_original() {
    let grades = vec![3, 1, 2];
    median(&grades);
    assert_eq!(grades, vec![3, 1, 2]);
}

/// A mediana funciona nos extremos de i32
#[test]
fn median_limits() {
    assert_eq!(median(&[i32::MAX, i32::MAX]), Some(i32::MAX as f64));
    assert_eq!(median(&[i32::MIN, i32::MIN]), Some(i32::MIN as f64));
    assert_eq!(median(&[i32::MIN, i32::MAX]), Some(-0.5));
}

/// Um valor repetido conta todas as vezes
#[test]
fn repeated_values() {
    assert_eq!(median(&[9, 1, 1]), Some(1.0));
}
