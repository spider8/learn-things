use super::*;

/// Soma só os pares
#[test]
fn pares() {
    assert_eq!(soma_dos_pares(&[3, 8, 5, 2]), 10);
    assert_eq!(soma_dos_pares(&[1, 3]), 0);
}

/// Dobra cada item no lugar
#[test]
fn dobra() {
    let mut v = vec![1, -2, 3];
    dobrar_todos(&mut v);
    assert_eq!(v, vec![2, -4, 6]);
}

/// O maior de uma lista
#[test]
fn maior_de_varios() {
    assert_eq!(maior(&[3, 8, 5, 2]), Some(8));
    assert_eq!(maior(&[-5, -1, -9]), Some(-1));
}

/// Lista vazia não tem maior
#[test]
fn maior_vazia() {
    assert_eq!(maior(&[]), None);
}
