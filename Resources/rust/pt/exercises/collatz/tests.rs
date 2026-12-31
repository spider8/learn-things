use super::*;

/// Um par é dividido por 2
#[test]
fn even_halves() {
    assert_eq!(next(6), 3);
    assert_eq!(next(16), 8);
}

/// Um ímpar vira 3n + 1
#[test]
fn odd_triples() {
    assert_eq!(next(3), 10);
    assert_eq!(next(1), 4);
}

/// O 1 já chegou: zero passos
#[test]
fn one_is_done() {
    assert_eq!(steps(1), 0);
}

/// O 6 leva 8 passos
#[test]
fn six() {
    assert_eq!(steps(6), 8);
}

/// O 27 leva 111 passos e passa de 9 mil no caminho
#[test]
fn twenty_seven() {
    assert_eq!(steps(27), 111);
}
