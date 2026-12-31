use super::*;

/// Inverte as letras
#[test]
fn reverses() {
    assert_eq!(reverse("rust"), "tsur");
}

/// Letras acentuadas continuam inteiras
#[test]
fn reverses_accents() {
    assert_eq!(reverse("ação"), "oãça");
}

/// Texto vazio continua vazio
#[test]
fn reverses_empty() {
    assert_eq!(reverse(""), "");
}

/// Uma palavra palíndromo
#[test]
fn word() {
    assert!(is_palindrome("radar"));
    assert!(!is_palindrome("rust"));
}

/// Ignora espaços e maiúsculas
#[test]
fn sentence() {
    assert!(is_palindrome("A sacada da casa"));
    assert!(is_palindrome("Ame a ema"));
    assert!(!is_palindrome("A casa da sacada"));
}

/// Letras acentuadas também ficam inteiras e ignoram maiúsculas
#[test]
fn accented_palindrome() {
    assert!(is_palindrome("Ó dó"));
}
