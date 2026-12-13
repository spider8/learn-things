use super::*;

/// Counts the vowels, with and without accents
#[test]
fn vowels() {
    assert_eq!(count_vowels("Programming in Rust"), 5);
    assert_eq!(count_vowels("café"), 2);
}

/// Uppercase letters count too
#[test]
fn uppercase() {
    assert_eq!(count_vowels("AEIOU"), 5);
}

/// No vowels, zero
#[test]
fn none() {
    assert_eq!(count_vowels("xyz"), 0);
}

/// Accented uppercase vowels count too
#[test]
fn accented_uppercase() {
    assert_eq!(count_vowels("ÁÉÍÓÚ"), 5);
    assert_eq!(count_vowels("CAFÉ"), 2);
}
