use super::*;

/// Soma sem estouro
#[test]
fn case_1() {
    assert_eq!(add("2147483647", "1"), Ok(2147483648));
}

/// O primeiro erro tem prioridade
#[test]
fn case_2() {
    assert_eq!(add("", "x").unwrap_err(), "".parse::<i32>().unwrap_err());
}

/// Erro na segunda entrada
#[test]
fn case_3() {
    assert!(add("1", "x").is_err());
}

/// Um número que não cabe num i32 é erro
#[test]
fn case_4() {
    assert!(add("2147483648", "0").is_err());
    assert!(add("0", "-3000000000").is_err());
}
