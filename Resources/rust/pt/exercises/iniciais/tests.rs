use super::*;

/// Aceita um String emprestado
#[test]
fn from_string() {
    let name = String::from("Ada King Lovelace");
    assert_eq!(initials(&name), "AKL");
}

/// Aceita texto entre aspas
#[test]
fn from_literal() {
    assert_eq!(initials("Grace Brewster Hopper"), "GBH");
}

/// Conta palavras de qualquer texto
#[test]
fn counts() {
    assert_eq!(word_count("um dois três"), 3);
    assert_eq!(word_count(&String::from("só")), 1);
}
