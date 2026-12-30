use super::*;

/// Soma todos os itens
#[test]
fn soma_tudo() {
    assert_eq!(soma(&[3, 7, 9, 4, 10]), 33);
}

/// A soma de uma slice vazia é zero
#[test]
fn soma_vazia() {
    assert_eq!(soma(&[]), 0);
}

/// Tira o primeiro e o último
#[test]
fn tira_as_pontas() {
    assert_eq!(sem_as_pontas(&[3, 7, 9, 4, 10]), &[7, 9, 4]);
}

/// Com dois itens ou menos, não sobra nada
#[test]
fn curtas() {
    assert_eq!(sem_as_pontas(&[1, 2]), &[] as &[i32]);
    assert_eq!(sem_as_pontas(&[5]), &[] as &[i32]);
    assert_eq!(sem_as_pontas(&[]), &[] as &[i32]);
}

/// Funciona com um Vec e com um trecho
#[test]
fn com_vec() {
    let lista = vec![1, 2, 3, 4];
    assert_eq!(soma(sem_as_pontas(&lista)), 5);
    assert_eq!(soma(&lista[2..]), 7);
}

/// Com três itens, sobra o do meio
#[test]
fn tres_itens() {
    assert_eq!(sem_as_pontas(&[1, 2, 3]), &[2]);
}
