use super::*;

/// Devolve a mais longa, em letras
#[test]
fn mais_longa_vence() {
    assert_eq!(mais_longa("uva", "abacaxi"), "abacaxi");
    assert_eq!(mais_longa("melancia", "figo"), "melancia");
}

/// No empate, fica a primeira
#[test]
fn empate() {
    assert_eq!(mais_longa("maçã", "kiwi"), "maçã");
}

/// Letras acentuadas contam como uma letra, não pelos bytes
#[test]
fn acentos() {
    assert_eq!(mais_longa("lua", "céu"), "lua");
    assert_eq!(mais_longa("mel", "pão"), "mel");
}

/// O resultado vale enquanto os dois textos valem
#[test]
fn com_string() {
    let a = String::from("pêssego");
    let b = String::from("lima");
    assert_eq!(mais_longa(&a, &b), "pêssego");
}
