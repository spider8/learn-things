use super::*;

/// Conta as palavras sem tomar o texto
#[test]
fn counts() {
    let sentence = String::from("um dois três");
    assert_eq!(count_words(&sentence), 3);
    assert_eq!(sentence, "um dois três");
}

/// Acha a maior palavra; no empate, a primeira
#[test]
fn longest() {
    let sentence = String::from("um dois cinco");
    assert_eq!(longest_word(&sentence), "cinco");
    assert_eq!(longest_word(&String::from("ab cd")), "ab");
}

/// O resumo junta tudo, e a frase continua com quem chamou
#[test]
fn full_summary() {
    let sentence = String::from("emprestar custa menos que copiar");
    assert_eq!(summary(&sentence), "5 palavras, a maior é \"emprestar\" em \"emprestar custa menos que copiar\"");
    assert_eq!(sentence.len(), 32);
}
