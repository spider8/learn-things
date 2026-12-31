use super::*;

/// Conta as vogais, maiúsculas e minúsculas
#[test]
fn counts_vowels() {
    let text = String::from("Rust empresta");
    assert_eq!(vowels(&text), 4);
    assert_eq!(vowels(&String::from("AEIOU")), 5);
}

/// Sem vogais, zero
#[test]
fn no_vowels() {
    assert_eq!(vowels(&String::from("rst")), 0);
}

/// Depois de contar, o texto continua com quem chamou
#[test]
fn text_stays() {
    let text = String::from("ainda aqui");
    let n = vowels(&text);
    assert_eq!(n, 6);
    assert_eq!(text, "ainda aqui");
}

/// Completar acrescenta o ponto final
#[test]
fn adds_period() {
    let mut text = String::from("fim");
    add_period(&mut text);
    assert_eq!(text, "fim.");
}

/// Se já termina em ponto, não acrescenta outro
#[test]
fn already_has_period() {
    let mut text = String::from("pronto.");
    add_period(&mut text);
    add_period(&mut text);
    assert_eq!(text, "pronto.");
}

/// Um ponto no meio não é o ponto final
#[test]
fn period_in_the_middle() {
    let mut text = String::from("Oi. Tudo bem");
    add_period(&mut text);
    assert_eq!(text, "Oi. Tudo bem.");
}

/// Uma vogal com acento não conta
#[test]
fn accented_vowels() {
    assert_eq!(vowels(&String::from("ação")), 2);
}
