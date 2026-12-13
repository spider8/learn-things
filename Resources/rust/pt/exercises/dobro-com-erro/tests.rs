use super::*;

/// O dobro de um número
#[test]
fn dobra() {
    assert_eq!(dobro("21"), Ok(42));
    assert_eq!(dobro(" -3 "), Ok(-6));
}

/// Texto que não é número devolve o erro
#[test]
fn erro() {
    assert!(dobro("vinte").is_err());
}
