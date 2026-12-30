use super::*;

/// A primeira e a última palavra
#[test]
fn pontas() {
    let f = Frase::nova("quem tem pressa come cru");
    assert_eq!(f.primeira_palavra(), "quem");
    assert_eq!(f.ultima_palavra(), "cru");
}

/// Espaços a mais não contam como palavras
#[test]
fn espacos() {
    let f = Frase::nova("  devagar   se vai ao longe  ");
    assert_eq!(f.primeira_palavra(), "devagar");
    assert_eq!(f.ultima_palavra(), "longe");
}

/// A mais longa em letras; no empate, a primeira
#[test]
fn mais_longa() {
    assert_eq!(Frase::nova("quem tem pressa come cru").palavra_mais_longa(), "pressa");
    assert_eq!(Frase::nova("pé ão mão").palavra_mais_longa(), "mão");
    assert_eq!(Frase::nova("sol mar céu").palavra_mais_longa(), "sol");
}

/// Uma frase vazia devolve texto vazio
#[test]
fn vazia() {
    let f = Frase::nova("   ");
    assert_eq!(f.primeira_palavra(), "");
    assert_eq!(f.ultima_palavra(), "");
    assert_eq!(f.palavra_mais_longa(), "");
}

/// As palavras continuam valendo depois que a Frase acaba
#[test]
fn sobrevive_a_frase() {
    let texto = String::from("água mole em pedra dura");
    let palavra;
    {
        let f = Frase::nova(&texto);
        palavra = f.palavra_mais_longa();
    }
    assert_eq!(palavra, "pedra");
}

/// Uma letra a mais já basta, mesmo contra uma palavra acentuada
#[test]
fn uma_letra_a_mais() {
    assert_eq!(Frase::nova("ação verde").palavra_mais_longa(), "verde");
}
