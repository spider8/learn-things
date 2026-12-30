use super::*;

/// Reverses the letters
#[test]
fn reverses() {
    assert_eq!(reverse("rust"), "tsur");
}

/// Accented letters stay whole
#[test]
fn reverses_accents() {
    assert_eq!(reverse("café"), "éfac");
}

/// Empty text stays empty
#[test]
fn reverses_empty() {
    assert_eq!(reverse(""), "");
}

/// A palindrome word
#[test]
fn word() {
    assert!(is_palindrome("radar"));
    assert!(!is_palindrome("rust"));
}

/// Ignores spaces and case
#[test]
fn sentence() {
    assert!(is_palindrome("Never odd or even"));
    assert!(is_palindrome("Step on no pets"));
    assert!(!is_palindrome("Never even or odd"));
}

/// Accented letters stay whole and ignore case too
#[test]
fn accented_palindrome() {
    assert!(is_palindrome("Été"));
}
