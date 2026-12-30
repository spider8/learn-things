use super::*;

/// Soma as letras de todas as frases
#[test]
fn todas_as_frases() {
    let frases = ["olá", "", "mundo"].map(String::from).to_vec();
    assert_eq!(total_de_letras(frases), 8);
}

/// Lista vazia
#[test]
fn lista_vazia() {
    assert_eq!(total_de_letras(Vec::new()), 0);
}

/// Uma letra acentuada conta como uma
#[test]
fn letras_acentuadas() {
    assert_eq!(total_de_letras(vec![String::from("café"), String::from("maçã")]), 8);
}
