use super::*;

/// From 3 to 0, including zero
#[test]
fn counts_to_zero() {
    assert_eq!(count_down(3), vec![3, 2, 1, 0]);
}

/// Starting at 0, only zero
#[test]
fn starts_at_zero() {
    assert_eq!(count_down(0), vec![0]);
}

/// A long count has one number more than where it starts
#[test]
fn long_count() {
    let numbers = count_down(1000);
    assert_eq!(numbers.len(), 1001);
    assert_eq!(numbers[1000], 0);
}
