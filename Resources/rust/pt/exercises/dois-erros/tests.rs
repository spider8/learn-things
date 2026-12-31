use super::*;

/// Preço vezes quantidade
#[test]
fn multiplies() {
    assert_eq!(total("2.5", "4").unwrap(), 10.0);
    assert_eq!(total(" 3 ", " 2 ").unwrap(), 6.0);
}

/// O erro do preço chega com a mensagem dele
#[test]
fn invalid_price() {
    let error = total("dois", "4").unwrap_err();
    assert!(error.to_string().contains("invalid float literal"), "{error}");
}

/// O erro da quantidade chega com a mensagem dele
#[test]
fn invalid_quantity() {
    let error = total("2.5", "quatro").unwrap_err();
    assert!(error.to_string().contains("invalid digit found in string"), "{error}");
}
