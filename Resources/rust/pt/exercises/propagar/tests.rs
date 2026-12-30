use super::*;

/// Soma sem estouro
#[test]
fn caso_1() {
    assert_eq!(somar("2147483647", "1"), Ok(2147483648));
}

/// O primeiro erro tem prioridade
#[test]
fn caso_2() {
    assert_eq!(somar("", "x").unwrap_err(), "".parse::<i32>().unwrap_err());
}

/// Erro na segunda entrada
#[test]
fn caso_3() {
    assert!(somar("1", "x").is_err());
}

/// Um número que não cabe num i32 é erro
#[test]
fn caso_4() {
    assert!(somar("2147483648", "0").is_err());
    assert!(somar("0", "-3000000000").is_err());
}
