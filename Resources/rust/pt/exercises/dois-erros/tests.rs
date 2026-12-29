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
    assert_eq!(erro.to_string(), "invalid float literal");
}

/// O erro da quantidade chega com a mensagem dele
#[test]
fn quantidade_invalida() {
    let erro = total("2.5", "quatro").unwrap_err();
    assert_eq!(erro.to_string(), "invalid digit found in string");
}
