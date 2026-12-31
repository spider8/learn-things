use super::*;

/// Linha válida com espaços e sinal
#[test]
fn case_1() {
    assert_eq!(parse_reading(" Sol , -12 "), Ok(("Sol", -12)));
}

/// Sem vírgula
#[test]
fn case_2() {
    assert_eq!(parse_reading("Sol"), Err(LineError::MissingComma));
    assert_eq!(parse_reading("  "), Err(LineError::MissingComma));
}

/// Nome vazio tem prioridade sobre número inválido
#[test]
fn case_3() {
    assert_eq!(parse_reading("  , abc"), Err(LineError::EmptyName));
}

/// Vírgula extra ou número fora de i32
#[test]
fn case_4() {
    for s in ["Lua,1,2", "Lua,3000000000", "Lua,"] {
        assert_eq!(parse_reading(s), Err(LineError::InvalidNumber));
    }
}
