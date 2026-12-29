use super::*;

/// Price times quantity
#[test]
fn multiplies() {
    assert_eq!(total("2.5", "4").unwrap(), 10.0);
    assert_eq!(total(" 3 ", " 2 ").unwrap(), 6.0);
}

/// The error of the price arrives with its message
#[test]
fn invalid_price() {
    let error = total("two", "4").unwrap_err();
    assert_eq!(error.to_string(), "invalid float literal");
}

/// The error of the quantity arrives with its message
#[test]
fn invalid_quantity() {
    let error = total("2.5", "four").unwrap_err();
    assert_eq!(error.to_string(), "invalid digit found in string");
}
