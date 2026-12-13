use super::*;

/// Includes negatives and zero
#[test]
fn case_1() {
    assert_eq!(evens(-2, 2), 3);
}

/// A single even number
#[test]
fn case_2() {
    assert_eq!(evens(8, 8), 1);
}

/// Reversed range
#[test]
fn case_3() {
    assert_eq!(evens(4, 2), 0);
}

/// Upper limit of i16
#[test]
fn case_4() {
    assert_eq!(evens(32766, 32767), 1);
}
