use super::*;

/// Counts the vowels, uppercase and lowercase
#[test]
fn counts_vowels() {
    let text = String::from("Rust borrows");
    assert_eq!(vowels(&text), 3);
    assert_eq!(vowels(&String::from("AEIOU")), 5);
}

/// No vowels, zero
#[test]
fn no_vowels() {
    assert_eq!(vowels(&String::from("rst")), 0);
}

/// After counting, the caller still has the text
#[test]
fn text_stays() {
    let text = String::from("still here");
    let n = vowels(&text);
    assert_eq!(n, 3);
    assert_eq!(text, "still here");
}

/// add_period appends the period
#[test]
fn adds_period() {
    let mut text = String::from("the end");
    add_period(&mut text);
    assert_eq!(text, "the end.");
}

/// If it already ends in a period, it doesn't add another
#[test]
fn already_has_period() {
    let mut text = String::from("done.");
    add_period(&mut text);
    add_period(&mut text);
    assert_eq!(text, "done.");
}

/// A period in the middle is not the final one
#[test]
fn period_in_the_middle() {
    let mut text = String::from("a.m. or p.m");
    add_period(&mut text);
    assert_eq!(text, "a.m. or p.m.");
}

/// An accented vowel is not in the list
#[test]
fn accented_vowels() {
    assert_eq!(vowels(&String::from("naïve café")), 3);
}
