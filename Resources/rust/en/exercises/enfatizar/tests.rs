use super::*;

/// Once: it gets one exclamation mark
#[test]
fn once() {
    assert_eq!(emphasize(String::from("hey")), "hey!");
}

/// Twice: it gets two
#[test]
fn twice() {
    assert_eq!(emphasize_twice(String::from("wow")), "wow!!");
}

/// An empty string becomes just the two marks
#[test]
fn empty() {
    assert_eq!(emphasize_twice(String::new()), "!!");
}
