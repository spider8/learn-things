use super::*;

/// Uma porta comum
#[test]
fn valid_port() {
    assert_eq!(parse_port("8080"), Ok(8080));
    assert_eq!(parse_port("1024"), Ok(1024));
}

/// Espaços em volta não atrapalham
#[test]
fn with_spaces() {
    assert_eq!(parse_port("  3000\n"), Ok(3000));
}

/// Texto vazio, ou só espaços, é Empty
#[test]
fn empty() {
    assert_eq!(parse_port(""), Err(PortError::Empty));
    assert_eq!(parse_port("   "), Err(PortError::Empty));
}

/// Texto que não é número, ou número grande demais para u16
#[test]
fn not_a_number() {
    assert_eq!(parse_port("http"), Err(PortError::NotANumber));
    assert_eq!(parse_port("70000"), Err(PortError::NotANumber));
    assert_eq!(parse_port("-1"), Err(PortError::NotANumber));
}

/// Abaixo de 1024 é reservada, e o erro diz qual
#[test]
fn reserved() {
    assert_eq!(parse_port("22"), Err(PortError::Reserved(22)));
    assert_eq!(parse_port("1023"), Err(PortError::Reserved(1023)));
    assert_eq!(parse_port("0"), Err(PortError::Reserved(0)));
}
