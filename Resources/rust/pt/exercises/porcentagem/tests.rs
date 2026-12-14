use super::*;

/// 1 de 3 é 33%
#[test]
fn um_terco() {
    assert_eq!(porcentagem(1, 3), 33);
}

/// 2 de 3 arredonda para 67%
#[test]
fn dois_tercos_arredonda_para_cima() {
    assert_eq!(porcentagem(2, 3), 67);
}

/// O todo é 100%
#[test]
fn o_todo() {
    assert_eq!(porcentagem(5, 5), 100);
}

/// Nada é 0%
#[test]
fn nada() {
    assert_eq!(porcentagem(0, 8), 0);
}

/// Total zero dá 0, sem dividir por zero
#[test]
fn total_zero() {
    assert_eq!(porcentagem(3, 0), 0);
}

/// Números grandes não estouram
#[test]
fn numeros_grandes() {
    assert_eq!(porcentagem(3_000_000_000, 4_000_000_000), 75);
}

/// Na metade exata, arredonda para cima
#[test]
fn metade_arredonda_para_cima() {
    assert_eq!(porcentagem(29, 200), 15);
    assert_eq!(porcentagem(57, 200), 29);
    assert_eq!(porcentagem(1, 8), 13);
}
