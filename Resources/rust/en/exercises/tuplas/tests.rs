use super::*;

/// 17 divided by 5 is 3, remainder 2
#[test]
fn divides_with_remainder() {
    assert_eq!(divide(17, 5), (3, 2));
}

/// Exact division has a zero remainder
#[test]
fn divides_exactly() {
    assert_eq!(divide(20, 4), (5, 0));
}

/// Divisor larger than the dividend
#[test]
fn larger_divisor() {
    assert_eq!(divide(3, 7), (0, 3));
}

/// The midpoint between the origin and (4, 2) is (2, 1)
#[test]
fn simple_midpoint() {
    assert_eq!(midpoint((0.0, 0.0), (4.0, 2.0)), (2.0, 1.0));
}

/// The midpoint works with negative coordinates
#[test]
fn negative_midpoint() {
    assert_eq!(midpoint((-3.0, 5.0), (1.0, -1.0)), (-1.0, 2.0));
}

/// 135 minutes is 2 hours and 15 minutes
#[test]
fn converts_minutes() {
    assert_eq!(hours_and_minutes(135), (2, 15));
}

/// Less than an hour
#[test]
fn less_than_an_hour() {
    assert_eq!(hours_and_minutes(59), (0, 59));
}
