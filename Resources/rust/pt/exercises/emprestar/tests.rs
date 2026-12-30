use super::*;

/// Conta as vogais, maiúsculas e minúsculas
#[test]
fn conta_vogais() {
    let texto = String::from("Rust empresta");
    assert_eq!(vogais(&texto), 4);
    assert_eq!(vogais(&String::from("AEIOU")), 5);
}

/// Sem vogais, zero
#[test]
fn sem_vogais() {
    assert_eq!(vogais(&String::from("rst")), 0);
}

/// Depois de contar, o texto continua com quem chamou
#[test]
fn texto_continua() {
    let texto = String::from("ainda aqui");
    let n = vogais(&texto);
    assert_eq!(n, 6);
    assert_eq!(texto, "ainda aqui");
}

/// Completar acrescenta o ponto final
#[test]
fn completa() {
    let mut texto = String::from("fim");
    completar(&mut texto);
    assert_eq!(texto, "fim.");
}

/// Se já termina em ponto, não acrescenta outro
#[test]
fn ja_completo() {
    let mut texto = String::from("pronto.");
    completar(&mut texto);
    completar(&mut texto);
    assert_eq!(texto, "pronto.");
}

/// Um ponto no meio não é o ponto final
#[test]
fn ponto_no_meio() {
    let mut texto = String::from("Oi. Tudo bem");
    completar(&mut texto);
    assert_eq!(texto, "Oi. Tudo bem.");
}

/// Uma vogal com acento não conta
#[test]
fn vogais_acentuadas() {
    assert_eq!(vogais(&String::from("ação")), 2);
}
