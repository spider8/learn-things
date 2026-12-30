use super::*;

/// Inverte as letras
#[test]
fn inverte() {
    assert_eq!(inverter("rust"), "tsur");
}

/// Letras acentuadas continuam inteiras
#[test]
fn inverte_acentos() {
    assert_eq!(inverter("ação"), "oãça");
}

/// Texto vazio continua vazio
#[test]
fn inverte_vazio() {
    assert_eq!(inverter(""), "");
}

/// Uma palavra palíndromo
#[test]
fn palavra() {
    assert!(eh_palindromo("radar"));
    assert!(!eh_palindromo("rust"));
}

/// Ignora espaços e maiúsculas
#[test]
fn frase() {
    assert!(eh_palindromo("A sacada da casa"));
    assert!(eh_palindromo("Ame a ema"));
    assert!(!eh_palindromo("A casa da sacada"));
}

/// Letras acentuadas também ficam inteiras e ignoram maiúsculas
#[test]
fn palindromo_acentuado() {
    assert!(eh_palindromo("Ó dó"));
}
