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
