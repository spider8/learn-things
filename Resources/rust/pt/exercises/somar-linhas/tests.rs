use super::*;

/// Soma um número por linha
#[test]
fn soma() {
    assert_eq!(somar_linhas("10\n20\n-5"), Ok(25));
}

/// Linhas vazias e espaços são ignorados
#[test]
fn ignora_vazias() {
    assert_eq!(somar_linhas("\n  7 \n\n\n3\n"), Ok(10));
}

/// Um texto sem números soma zero
#[test]
fn vazio() {
    assert_eq!(somar_linhas(""), Ok(0));
}

/// Uma linha que não é número vira o erro do parse
#[test]
fn erro() {
    let erro = somar_linhas("10\nvinte\n30").unwrap_err();
    assert_eq!(erro.to_string(), "invalid digit found in string");
}

/// Números além do i32 também valem
#[test]
fn grandes() {
    assert_eq!(somar_linhas("3000000000\n3000000000"), Ok(6_000_000_000));
}
