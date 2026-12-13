use super::*;

/// The first word goes up to the first space
#[test]
fn first() {
    assert_eq!(first_word("borrowing is cheap"), "borrowing");
}

/// The last word starts after the last space
#[test]
fn last() {
    assert_eq!(last_word("borrowing is cheap"), "cheap");
}

/// A single word is both the first and the last
#[test]
fn single_word() {
    assert_eq!(first_word("rust"), "rust");
    assert_eq!(last_word("rust"), "rust");
}

/// Accents in the middle do not get in the way
#[test]
fn with_accents() {
    assert_eq!(first_word("naïve café"), "naïve");
    assert_eq!(last_word("naïve café"), "café");
}

/// Works with a borrowed String
#[test]
fn with_string() {
    let text = String::from("one two");
    assert_eq!(first_word(&text), "one");
    assert_eq!(last_word(&text), "two");
}
