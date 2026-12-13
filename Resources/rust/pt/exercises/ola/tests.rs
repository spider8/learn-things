use super::*;

/// Cumprimenta a Ana
#[test]
fn cumprimenta_ana() {
    assert_eq!(saudacao("Ana"), "Olá, Ana!");
}

/// Cumprimenta um nome composto
#[test]
fn cumprimenta_nome_composto() {
    assert_eq!(saudacao("Maria Clara"), "Olá, Maria Clara!");
}
