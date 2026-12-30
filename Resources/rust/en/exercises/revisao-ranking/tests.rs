use super::*;

/// Top tie
#[test]
fn case_1() {
    assert_eq!(leader(&[("A", 6), ("B", 9), ("C", 9)], 5), Some("B"));
}

/// Inclusive minimum
#[test]
fn case_2() {
    assert_eq!(leader(&[("A", 6)], 6), Some("A"));
}

/// No qualifiers
#[test]
fn case_3() {
    assert_eq!(leader(&[], 1), None);
    assert_eq!(leader(&[("A", 5)], 6), None);
}

/// With a minimum of zero, a score of zero qualifies
#[test]
fn case_4() {
    assert_eq!(leader(&[("A", 0), ("B", 0)], 0), Some("A"));
}
