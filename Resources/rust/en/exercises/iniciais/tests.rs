use super::*;

/// Accepts a borrowed String
#[test]
fn from_string() {
    let name = String::from("Ada King Lovelace");
    assert_eq!(initials(&name), "AKL");
}

/// Accepts a string literal
#[test]
fn from_literal() {
    assert_eq!(initials("Grace Brewster Hopper"), "GBH");
}

/// Counts the words of any text
#[test]
fn counts() {
    assert_eq!(word_count("one two three"), 3);
    assert_eq!(word_count(&String::from("alone")), 1);
}
