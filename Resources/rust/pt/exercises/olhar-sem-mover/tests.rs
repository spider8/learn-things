use super::*;

/// Com nome, a saudação e o número de letras
#[test]
fn com_nome() {
    assert_eq!(cartao(Some(String::from("Ana"))), "olá, Ana (3)");
}

/// Sem nome, só a saudação
#[test]
fn sem_nome() {
    assert_eq!(cartao(None), "olá (0)");
}

/// Uma letra com acento conta uma vez
#[test]
fn com_acento() {
    assert_eq!(cartao(Some(String::from("José"))), "olá, José (4)");
}
