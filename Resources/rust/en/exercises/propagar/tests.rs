use super::*;

/// Addition without overflow
#[test]
fn case_1() {
    assert_eq!(add("2147483647", "1"), Ok(2147483648));
}

/// First error takes priority
#[test]
fn case_2() {
    assert_eq!(add("", "x").unwrap_err(), "".parse::<i32>().unwrap_err());
}

/// Second input fails
#[test]
fn case_3() {
    assert!(add("1", "x").is_err());
}

/// A number that does not fit in an i32 is an error
#[test]
fn case_4() {
    assert!(add("2147483648", "0").is_err());
    assert!(add("0", "-3000000000").is_err());
}
