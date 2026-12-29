use super::*;

/// Preço vezes quantidade
#[test]
fn multiplica() {
    assert_eq!(total("2.5", "4").unwrap(), 10.0);
    assert_eq!(total(" 3 ", " 2 ").unwrap(), 6.0);
}

/// O erro do preço chega com a mensagem dele
#[test]
fn preco_invalido() {
    let erro = total("dois", "4").unwrap_err();
    assert!(erro.to_string().contains("invalid float literal"), "{erro}");
}

/// O erro da quantidade chega com a mensagem dele
#[test]
fn quantidade_invalida() {
    let erro = total("2.5", "quatro").unwrap_err();
    assert!(erro.to_string().contains("invalid digit found in string"), "{erro}");
}
