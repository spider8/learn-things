use super::*;

/// Adds both halves
#[test]
fn both_halves() {
    assert_eq!(sum_in_two(&[2, 4, 6, 8]), 20);
}

/// Odd length: no number is left out
#[test]
fn odd_length() {
    assert_eq!(sum_in_two(&[1, 2, 3, 4, 5]), 15);
}

/// Zero items and one item
#[test]
fn zero_and_one() {
    assert_eq!(sum_in_two(&[]), 0);
    assert_eq!(sum_in_two(&[7]), 7);
}

/// The total does not fit in an i32
#[test]
fn large_total() {
    assert_eq!(sum_in_two(&[i32::MAX, i32::MAX, 1]), 4294967295);
    assert_eq!(sum_in_two(&[i32::MIN, i32::MIN]), -4294967296);
}
