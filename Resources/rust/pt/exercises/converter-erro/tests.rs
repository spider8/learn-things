use super::*;

/// Uma idade comum
#[test]
fn idade() {
    assert!(matches!(ler_idade(" 31 "), Ok(31)));
}

/// Texto que não é número vira NaoNumero, com o erro original dentro
#[test]
fn nao_numero() {
    match ler_idade("trinta") {
        Err(ErroDeIdade::NaoNumero(e)) => assert_eq!(e.to_string(), "invalid digit found in string"),
        outro => panic!("esperava NaoNumero, veio {outro:?}"),
    }
}

/// Fora de 0 a 150 é Impossivel
#[test]
fn impossivel() {
    assert!(matches!(ler_idade("200"), Err(ErroDeIdade::Impossivel(200))));
    assert!(matches!(ler_idade("-1"), Err(ErroDeIdade::Impossivel(-1))));
}

/// A conversão também vale fora de ler_idade
#[test]
fn from() {
    let erro = "x".parse::<i32>().unwrap_err();
    assert!(matches!(ErroDeIdade::from(erro), ErroDeIdade::NaoNumero(_)));
}
