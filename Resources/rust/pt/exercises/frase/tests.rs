use super::*;

/// A primeira e a última palavra
#[test]
fn ends() {
    let s = Sentence::new("quem tem pressa come cru");
    assert_eq!(s.first_word(), "quem");
    assert_eq!(s.last_word(), "cru");
}

/// Espaços a mais não contam como palavras
#[test]
fn spaces() {
    let s = Sentence::new("  devagar   se vai ao longe  ");
    assert_eq!(s.first_word(), "devagar");
    assert_eq!(s.last_word(), "longe");
}

/// A mais longa em letras; no empate, a primeira
#[test]
fn longest() {
    assert_eq!(Sentence::new("quem tem pressa come cru").longest_word(), "pressa");
    assert_eq!(Sentence::new("pé ão mão").longest_word(), "mão");
    assert_eq!(Sentence::new("sol mar céu").longest_word(), "sol");
}

/// Uma frase vazia devolve texto vazio
#[test]
fn empty() {
    let s = Sentence::new("   ");
    assert_eq!(s.first_word(), "");
    assert_eq!(s.last_word(), "");
    assert_eq!(s.longest_word(), "");
}

/// As palavras continuam valendo depois que a Sentence acaba
#[test]
fn outlives_the_sentence() {
    let text = String::from("água mole em pedra dura");
    let word;
    {
        let s = Sentence::new(&text);
        word = s.longest_word();
    }
    assert_eq!(word, "pedra");
}

/// Uma letra a mais já basta, mesmo contra uma palavra acentuada
#[test]
fn one_letter_more() {
    assert_eq!(Sentence::new("ação verde").longest_word(), "verde");
}
