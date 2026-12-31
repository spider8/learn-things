use super::*;

/// Soma um número por linha
#[test]
fn adds() {
    assert_eq!(sum_lines("10\n20\n-5"), Ok(25));
}

/// Linhas vazias e espaços são ignorados
#[test]
fn skips_empty() {
    assert_eq!(sum_lines("\n  7 \n\n\n3\n"), Ok(10));
}

/// Um texto sem números soma zero
#[test]
fn empty() {
    assert_eq!(sum_lines(""), Ok(0));
}

/// Uma linha que não é número vira o erro do parse
#[test]
fn error() {
    let error = sum_lines("10\nvinte\n30").unwrap_err();
    assert_eq!(error.to_string(), "invalid digit found in string");
}

/// Números além do i32 também valem
#[test]
fn large() {
    assert_eq!(sum_lines("3000000000\n3000000000"), Ok(6_000_000_000));
}

/// Uma linha só com espaços, entre dois números, é ignorada
#[test]
fn only_spaces() {
    assert_eq!(sum_lines("3\n   \n\t\n4"), Ok(7));
}
