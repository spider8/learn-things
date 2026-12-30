use super::*;

/// A média de três notas
#[test]
fn media_simples() {
    assert_eq!(media(&[7.0, 8.0, 9.0]), Some(8.0));
}

/// Sem valores, sem média
#[test]
fn media_vazia() {
    assert_eq!(media(&[]), None);
}

/// Com quantidade ímpar, a mediana é o do meio depois de ordenar
#[test]
fn mediana_impar() {
    assert_eq!(mediana(&[9, 1, 5]), Some(5.0));
}

/// Com quantidade par, é a média dos dois do meio
#[test]
fn mediana_par() {
    assert_eq!(mediana(&[5, 1, 4, 2]), Some(3.0));
    assert_eq!(mediana(&[1, 2]), Some(1.5));
}

/// Sem valores, sem mediana
#[test]
fn mediana_vazia() {
    assert_eq!(mediana(&[]), None);
}

/// A lista original não muda de ordem
#[test]
fn nao_ordena_a_original() {
    let notas = vec![3, 1, 2];
    mediana(&notas);
    assert_eq!(notas, vec![3, 1, 2]);
}

/// A mediana funciona nos extremos de i32
#[test]
fn mediana_extremos() {
    assert_eq!(mediana(&[i32::MAX, i32::MAX]), Some(i32::MAX as f64));
    assert_eq!(mediana(&[i32::MIN, i32::MIN]), Some(i32::MIN as f64));
    assert_eq!(mediana(&[i32::MIN, i32::MAX]), Some(-0.5));
}

/// Um valor repetido conta todas as vezes
#[test]
fn valores_repetidos() {
    assert_eq!(mediana(&[9, 1, 1]), Some(1.0));
}
