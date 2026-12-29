use super::*;

/// With a name, the greeting and the number of letters
#[test]
fn with_name() {
    assert_eq!(badge(Some(String::from("Ana"))), "hello, Ana (3)");
}

/// With no name, only the greeting
#[test]
fn without_name() {
    assert_eq!(badge(None), "hello (0)");
}

/// An accented letter counts once
#[test]
fn with_accent() {
    assert_eq!(badge(Some(String::from("José"))), "hello, José (4)");
}
