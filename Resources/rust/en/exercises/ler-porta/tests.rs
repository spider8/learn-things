use super::*;

/// An ordinary port
#[test]
fn valid_port() {
    assert_eq!(parse_port("8080"), Ok(8080));
    assert_eq!(parse_port("1024"), Ok(1024));
}

/// Spaces around it are fine
#[test]
fn with_spaces() {
    assert_eq!(parse_port("  3000\n"), Ok(3000));
}

/// Empty text, or only spaces, is Empty
#[test]
fn empty() {
    assert_eq!(parse_port(""), Err(PortError::Empty));
    assert_eq!(parse_port("   "), Err(PortError::Empty));
}

/// Text that is not a number, or a number too large for u16
#[test]
fn not_a_number() {
    assert_eq!(parse_port("http"), Err(PortError::NotANumber));
    assert_eq!(parse_port("70000"), Err(PortError::NotANumber));
    assert_eq!(parse_port("-1"), Err(PortError::NotANumber));
}

/// Below 1024 is reserved, and the error says which port
#[test]
fn reserved() {
    assert_eq!(parse_port("22"), Err(PortError::Reserved(22)));
    assert_eq!(parse_port("1023"), Err(PortError::Reserved(1023)));
    assert_eq!(parse_port("0"), Err(PortError::Reserved(0)));
}
