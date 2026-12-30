use super::*;

/// Counts lines, chars, words and ranking
#[test]
fn case_1() {
    let r = analyze("Rust, rust!\nClean code — rust.", 2);
    assert_eq!(r.lines, 2);
    assert_eq!(r.chars, 30);
    assert_eq!(r.words, 5);
    assert_eq!(r.top_words, vec![("rust".into(), 3), ("clean".into(), 1)]);
}

/// Folds accented uppercase Unicode letters
#[test]
fn case_2() {
    let r = analyze("CAFÉ café! ÉCLAIR éclair", 3);
    assert_eq!(r.words, 4);
    assert_eq!(r.top_words, vec![("café".into(), 2), ("éclair".into(), 2)]);
}

/// Empty text and zero top
#[test]
fn case_3() {
    let r = analyze("", 5);
    assert_eq!(r, TextReport { lines: 0, words: 0, chars: 0, top_words: vec![] });
    let r2 = analyze("a b c", 0);
    assert_eq!(r2.words, 3);
    assert!(r2.top_words.is_empty());
}

/// A tie comes out in alphabetical order, not in the map's order
#[test]
fn case_4() {
    let r = analyze("plum pear fig cherry kiwi mango lemon grape", 8);
    let words: Vec<&str> = r.top_words.iter().map(|(w, _)| w.as_str()).collect();
    assert_eq!(words, ["cherry", "fig", "grape", "kiwi", "lemon", "mango", "pear", "plum"]);
}

/// Punctuation only leaves the ends of a word
#[test]
fn case_5() {
    let r = analyze("(well-known) well-known!", 5);
    assert_eq!(r.words, 2);
    assert_eq!(r.top_words, vec![("well-known".into(), 2)]);
}

/// Digits are part of a word
#[test]
fn case_6() {
    let r = analyze("Rust 2024: (2024) rust 7up", 2);
    assert_eq!(r.words, 5);
    assert_eq!(r.top_words, vec![("2024".into(), 2), ("rust".into(), 2)]);
}
