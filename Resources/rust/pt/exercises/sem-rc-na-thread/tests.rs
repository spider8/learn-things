use super::*;

/// Soma as letras de todas as frases
#[test]
fn every_phrase() {
    let phrases = ["olá", "", "mundo"].map(String::from).to_vec();
    assert_eq!(total_letters(phrases), 8);
}

/// Lista vazia
#[test]
fn empty_list() {
    assert_eq!(total_letters(Vec::new()), 0);
}

/// Uma letra acentuada conta como uma
#[test]
fn accented_letters() {
    assert_eq!(total_letters(vec![String::from("café"), String::from("maçã")]), 8);
}
