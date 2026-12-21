use super::*;

/// Valid line with spaces and sign
#[test]
fn case_1() {
    assert_eq!(parse_reading(" Sol , -12 "), Ok(("Sol", -12)));
}

/// Missing comma
#[test]
fn case_2() {
    assert_eq!(parse_reading("Sol"), Err(LineError::MissingComma));
    assert_eq!(parse_reading("  "), Err(LineError::MissingComma));
}

/// Empty name beats invalid number
#[test]
fn case_3() {
    assert_eq!(parse_reading("  , abc"), Err(LineError::EmptyName));
}

/// Extra comma or out-of-range i32
#[test]
fn case_4() {
    for s in ["Moon,1,2", "Moon,3000000000", "Moon,"] {
        assert_eq!(parse_reading(s), Err(LineError::InvalidNumber));
    }
}
