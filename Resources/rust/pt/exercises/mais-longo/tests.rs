use super::*;

/// Devolve a mais longa, em letras
#[test]
fn longer_wins() {
    assert_eq!(longest("uva", "abacaxi"), "abacaxi");
    assert_eq!(longest("melancia", "figo"), "melancia");
}

/// No empate, fica a primeira
#[test]
fn tie() {
    assert_eq!(longest("maçã", "kiwi"), "maçã");
}

/// Letras acentuadas contam como uma letra, não pelos bytes
#[test]
fn accents() {
    assert_eq!(longest("lua", "céu"), "lua");
    assert_eq!(longest("mel", "pão"), "mel");
}

/// O resultado vale enquanto os dois textos valem
#[test]
fn with_string() {
    let a = String::from("pêssego");
    let b = String::from("lima");
    assert_eq!(longest(&a, &b), "pêssego");
}
