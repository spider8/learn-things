use super::*;

/// Conta as vogais, com e sem acento
#[test]
fn vowels() {
    assert_eq!(count_vowels("Programação em Rust"), 7);
    assert_eq!(count_vowels("céu"), 2);
}

/// Maiúsculas também contam
#[test]
fn uppercase() {
    assert_eq!(count_vowels("AEIOU"), 5);
}

/// Sem vogais, zero
#[test]
fn none() {
    assert_eq!(count_vowels("xyz"), 0);
}

/// Vogais acentuadas contam também em maiúsculas
#[test]
fn accented_uppercase() {
    assert_eq!(count_vowels("ÁÉÍÓÚ"), 5);
    assert_eq!(count_vowels("AÇÃO"), 3);
}
