use super::*;

/// A primeira palavra vai até o primeiro espaço
#[test]
fn first() {
    assert_eq!(first_word("emprestar é barato"), "emprestar");
}

/// A última começa depois do último espaço
#[test]
fn last() {
    assert_eq!(last_word("emprestar é barato"), "barato");
}

/// Uma palavra só é a primeira e a última
#[test]
fn single_word() {
    assert_eq!(first_word("ferrugem"), "ferrugem");
    assert_eq!(last_word("ferrugem"), "ferrugem");
}

/// Acentos no meio não atrapalham
#[test]
fn with_accents() {
    assert_eq!(first_word("ação rápida"), "ação");
    assert_eq!(last_word("ação rápida"), "rápida");
}

/// Funciona com um String emprestado
#[test]
fn with_string() {
    let text = String::from("um dois");
    assert_eq!(first_word(&text), "um");
    assert_eq!(last_word(&text), "dois");
}
