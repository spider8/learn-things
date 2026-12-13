use super::*;

/// Counts the words without taking the text
#[test]
fn counts() {
    let sentence = String::from("one two three");
    assert_eq!(count_words(&sentence), 3);
    assert_eq!(sentence, "one two three");
}

/// Finds the longest word; on a tie, the first one
#[test]
fn longest() {
    let sentence = String::from("one two three");
    assert_eq!(longest_word(&sentence), "three");
    assert_eq!(longest_word(&String::from("ab cd")), "ab");
}

/// The summary puts it all together, and the caller keeps the sentence
#[test]
fn full_summary() {
    let sentence = String::from("borrowing costs less than copying");
    assert_eq!(summary(&sentence), "5 words, the longest is \"borrowing\" in \"borrowing costs less than copying\"");
    assert_eq!(sentence.len(), 33);
}
