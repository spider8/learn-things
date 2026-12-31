use super::*;

/// Com números inteiros
#[test]
fn integers() {
    assert_eq!(largest(&[3, 9, 2]), Some(&9));
    assert_eq!(smallest(&[3, 9, 2]), Some(&2));
}

/// O maior e o menor podem estar em qualquer posição
#[test]
fn positions() {
    assert_eq!(largest(&[8, 1, 3]), Some(&8));
    assert_eq!(smallest(&[4, 9, 1, 6]), Some(&1));
}

/// Com números negativos
#[test]
fn negatives() {
    assert_eq!(largest(&[-7, -3, -12]), Some(&-3));
    assert_eq!(smallest(&[-7, -3, -12]), Some(&-12));
}

/// Com textos, em ordem alfabética
#[test]
fn strings() {
    assert_eq!(largest(&["pera", "uva", "kiwi"]), Some(&"uva"));
    assert_eq!(smallest(&["pera", "uva", "kiwi"]), Some(&"kiwi"));
}

/// Com números fracionários
#[test]
fn floats() {
    assert_eq!(largest(&[1.5, 0.25, 1.75]), Some(&1.75));
}

/// Lista vazia não tem maior nem menor
#[test]
fn empty() {
    assert_eq!(largest::<i32>(&[]), None);
    assert_eq!(smallest::<char>(&[]), None);
}
