use super::*;

/// Um par é dividido por 2
#[test]
fn par_divide() {
    assert_eq!(proximo(6), 3);
    assert_eq!(proximo(16), 8);
}

/// Um ímpar vira 3n + 1
#[test]
fn impar_multiplica() {
    assert_eq!(proximo(3), 10);
    assert_eq!(proximo(1), 4);
}

/// O 1 já chegou: zero passos
#[test]
fn um_ja_chegou() {
    assert_eq!(passos(1), 0);
}

/// O 6 leva 8 passos
#[test]
fn seis() {
    assert_eq!(passos(6), 8);
}

/// O 27 leva 111 passos e passa de 9 mil no caminho
#[test]
fn vinte_e_sete() {
    assert_eq!(passos(27), 111);
}
