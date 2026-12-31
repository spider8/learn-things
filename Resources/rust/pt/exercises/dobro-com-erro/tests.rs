use super::*;

/// O dobro de um número
#[test]
fn doubles() {
    assert_eq!(double("21"), Ok(42));
    assert_eq!(double(" -3 "), Ok(-6));
}

/// Texto que não é número devolve o erro
#[test]
fn error() {
    assert!(double("vinte").is_err());
}
