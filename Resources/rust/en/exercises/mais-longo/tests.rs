use super::*;

/// Returns the longer one, in letters
#[test]
fn longer_wins() {
    assert_eq!(longest("grape", "pineapple"), "pineapple");
    assert_eq!(longest("watermelon", "fig"), "watermelon");
}

/// On a tie, the first one stays
#[test]
fn tie() {
    assert_eq!(longest("café", "kiwi"), "café");
}

/// An accented letter counts as one letter, not by its bytes
#[test]
fn accents() {
    assert_eq!(longest("moon", "café"), "moon");
    assert_eq!(longest("cream", "crème"), "cream");
}

/// The result is valid while both strings are
#[test]
fn with_string() {
    let a = String::from("apricot");
    let b = String::from("lime");
    assert_eq!(longest(&a, &b), "apricot");
}
