use super::*;

/// A primeira palavra vai até o primeiro espaço
#[test]
fn primeira() {
    assert_eq!(primeira_palavra("emprestar é barato"), "emprestar");
}

/// A última começa depois do último espaço
#[test]
fn ultima() {
    assert_eq!(ultima_palavra("emprestar é barato"), "barato");
}

/// Uma palavra só é a primeira e a última
#[test]
fn uma_palavra() {
    assert_eq!(primeira_palavra("ferrugem"), "ferrugem");
    assert_eq!(ultima_palavra("ferrugem"), "ferrugem");
}

/// Acentos no meio não atrapalham
#[test]
fn com_acentos() {
    assert_eq!(primeira_palavra("ação rápida"), "ação");
    assert_eq!(ultima_palavra("ação rápida"), "rápida");
}

/// Funciona com um String emprestado
#[test]
fn com_string() {
    let texto = String::from("um dois");
    assert_eq!(primeira_palavra(&texto), "um");
    assert_eq!(ultima_palavra(&texto), "dois");
}
