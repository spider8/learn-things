use super::*;

/// Uma idade comum
#[test]
fn age() {
    assert!(matches!(parse_age(" 31 "), Ok(31)));
}

/// Texto que não é número vira NotANumber, com o erro original dentro
#[test]
fn not_a_number() {
    match parse_age("trinta") {
        Err(AgeError::NotANumber(e)) => assert_eq!(e.to_string(), "invalid digit found in string"),
        other => panic!("esperava NotANumber, veio {other:?}"),
    }
}

/// Fora de 0 a 150 é Impossible
#[test]
fn impossible() {
    assert!(matches!(parse_age("200"), Err(AgeError::Impossible(200))));
    assert!(matches!(parse_age("-1"), Err(AgeError::Impossible(-1))));
}

/// A conversão também vale fora de parse_age
#[test]
fn from() {
    let error = "x".parse::<i32>().unwrap_err();
    assert!(matches!(AgeError::from(error), AgeError::NotANumber(_)));
}
