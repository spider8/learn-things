use super::*;

/// Adds the letters of every phrase
#[test]
fn every_phrase() {
    let phrases = ["hi", "", "world"].map(String::from).to_vec();
    assert_eq!(total_letters(phrases), 7);
}

/// Empty list
#[test]
fn empty_list() {
    assert_eq!(total_letters(Vec::new()), 0);
}

/// An accented letter counts as one
#[test]
fn accented_letters() {
    assert_eq!(total_letters(vec![String::from("café"), String::from("naïve")]), 9);
}
