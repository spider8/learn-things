use super::*;

/// An ordinary division gives Some, with the integer part
#[test]
fn divides() {
    assert_eq!(divide(10, 3), Some(3));
    assert_eq!(divide(-8, 2), Some(-4));
}

/// Dividing by zero gives None, without a panic
#[test]
fn by_zero() {
    assert_eq!(divide(1, 0), None);
}

/// Adding two values that are present
#[test]
fn sum_present() {
    assert_eq!(add(Some(5), Some(3)), Some(8));
}

/// If one is missing, the sum is missing too
#[test]
fn sum_with_missing() {
    assert_eq!(add(Some(5), None), None);
    assert_eq!(add(None, Some(3)), None);
    assert_eq!(add(None, None), None);
}

/// or_zero turns a missing value into zero
#[test]
fn zero() {
    assert_eq!(or_zero(Some(7)), 7);
    assert_eq!(or_zero(None), 0);
}
