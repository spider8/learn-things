use super::*;

/// Aceita um String emprestado
#[test]
fn de_string() {
    let nome = String::from("Ada King Lovelace");
    assert_eq!(iniciais(&nome), "AKL");
}

/// Aceita texto entre aspas
#[test]
fn de_literal() {
    assert_eq!(iniciais("Grace Brewster Hopper"), "GBH");
}

/// Conta palavras de qualquer texto
#[test]
fn conta() {
    assert_eq!(quantas_palavras("um dois três"), 3);
    assert_eq!(quantas_palavras(&String::from("só")), 1);
}
