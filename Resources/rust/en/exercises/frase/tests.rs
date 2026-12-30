use super::*;

/// The first and the last word
#[test]
fn ends() {
    let s = Sentence::new("slow and steady wins the race");
    assert_eq!(s.first_word(), "slow");
    assert_eq!(s.last_word(), "race");
}

/// Extra spaces do not count as words
#[test]
fn spaces() {
    let s = Sentence::new("  look   before you leap  ");
    assert_eq!(s.first_word(), "look");
    assert_eq!(s.last_word(), "leap");
}

/// The longest in letters; on a tie, the first
#[test]
fn longest() {
    assert_eq!(Sentence::new("slow and steady wins the race").longest_word(), "steady");
    assert_eq!(Sentence::new("a naïve idea").longest_word(), "naïve");
    assert_eq!(Sentence::new("moon star café").longest_word(), "moon");
}

/// An empty sentence returns an empty string
#[test]
fn empty() {
    let s = Sentence::new("   ");
    assert_eq!(s.first_word(), "");
    assert_eq!(s.last_word(), "");
    assert_eq!(s.longest_word(), "");
}

/// The words are still valid after the Sentence is gone
#[test]
fn outlives_the_sentence() {
    let text = String::from("still waters run deep");
    let word;
    {
        let s = Sentence::new(&text);
        word = s.longest_word();
    }
    assert_eq!(word, "waters");
}

/// One letter more is enough, even against an accented word
#[test]
fn one_letter_more() {
    assert_eq!(Sentence::new("naïve robots").longest_word(), "robots");
}
