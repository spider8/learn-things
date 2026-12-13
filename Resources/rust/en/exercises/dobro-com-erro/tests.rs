use super::*;

/// Double a number
#[test]
fn doubles() {
    assert_eq!(double("21"), Ok(42));
    assert_eq!(double(" -3 "), Ok(-6));
}

/// Text that is not a number returns the error
#[test]
fn error() {
    assert!(double("twenty").is_err());
}
