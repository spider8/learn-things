use super::*;

/// Com nome, a saudação e o número de letras
#[test]
fn with_name() {
    assert_eq!(badge(Some(String::from("Ana"))), "olá, Ana (3)");
}

/// Sem nome, só a saudação
#[test]
fn without_name() {
    assert_eq!(badge(None), "olá (0)");
}

/// Uma letra com acento conta uma vez
#[test]
fn with_accent() {
    assert_eq!(badge(Some(String::from("José"))), "olá, José (4)");
}
