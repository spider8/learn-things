use super::*;

/// Conta as palavras sem tomar o texto
#[test]
fn conta() {
    let frase = String::from("um dois três");
    assert_eq!(contar_palavras(&frase), 3);
    assert_eq!(frase, "um dois três");
}

/// Acha a maior palavra; no empate, a primeira
#[test]
fn maior() {
    let frase = String::from("um dois cinco");
    assert_eq!(maior_palavra(&frase), "cinco");
    assert_eq!(maior_palavra(&String::from("ab cd")), "ab");
}

/// O resumo junta tudo, e a frase continua com quem chamou
#[test]
fn resumo_completo() {
    let frase = String::from("emprestar custa menos que copiar");
    assert_eq!(resumo(&frase), "5 palavras, a maior é \"emprestar\" em \"emprestar custa menos que copiar\"");
    assert_eq!(frase.len(), 32);
}
