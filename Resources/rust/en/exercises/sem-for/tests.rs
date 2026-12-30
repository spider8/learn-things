use super::*;

/// Sum of the squares
#[test]
fn squares() {
    assert_eq!(sum_of_squares(&[1, 2, 3]), 14);
    assert_eq!(sum_of_squares(&[-2]), 4);
    assert_eq!(sum_of_squares(&[]), 0);
}

/// Words with at least the minimum number of letters, in order
#[test]
fn long() {
    assert_eq!(long_words("a naïve robin sang in the willow", 5), vec!["naïve", "robin", "willow"]);
    assert!(long_words("a b c", 2).is_empty());
}

/// All greater than zero
#[test]
fn positive() {
    assert!(all_positive(&[3, 1, 4]));
    assert!(!all_positive(&[3, 0, 4]));
    assert!(!all_positive(&[-1]));
}

/// Empty list: there is none that is not positive
#[test]
fn positive_empty() {
    assert!(all_positive(&[]));
}

/// Letters are counted, not bytes, and a line break separates words too
#[test]
fn long_in_letters() {
    assert_eq!(long_words("café latte", 5), vec!["latte"]);
    assert_eq!(long_words("slow\nand steady", 4), vec!["slow", "steady"]);
}
