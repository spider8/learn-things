use super::*;

/// Com números inteiros
#[test]
fn inteiros() {
    assert_eq!(maior(&[3, 9, 2]), Some(&9));
    assert_eq!(menor(&[3, 9, 2]), Some(&2));
}

/// O maior e o menor podem estar em qualquer posição
#[test]
fn posicoes() {
    assert_eq!(maior(&[8, 1, 3]), Some(&8));
    assert_eq!(menor(&[4, 9, 1, 6]), Some(&1));
}

/// Com números negativos
#[test]
fn negativos() {
    assert_eq!(maior(&[-7, -3, -12]), Some(&-3));
    assert_eq!(menor(&[-7, -3, -12]), Some(&-12));
}

/// Com textos, em ordem alfabética
#[test]
fn textos() {
    assert_eq!(maior(&["pera", "uva", "kiwi"]), Some(&"uva"));
    assert_eq!(menor(&["pera", "uva", "kiwi"]), Some(&"kiwi"));
}

/// Com números fracionários
#[test]
fn fracionarios() {
    assert_eq!(maior(&[1.5, 0.25, 1.75]), Some(&1.75));
}

/// Lista vazia não tem maior nem menor
#[test]
fn vazia() {
    assert_eq!(maior::<i32>(&[]), None);
    assert_eq!(menor::<char>(&[]), None);
}
