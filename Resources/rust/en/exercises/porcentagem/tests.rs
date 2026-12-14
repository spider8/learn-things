use super::*;

/// 1 out of 3 is 33%
#[test]
fn one_third() {
    assert_eq!(percentage(1, 3), 33);
}

/// 2 out of 3 rounds to 67%
#[test]
fn two_thirds_rounds_up() {
    assert_eq!(percentage(2, 3), 67);
}

/// The whole is 100%
#[test]
fn the_whole() {
    assert_eq!(percentage(5, 5), 100);
}

/// Nothing is 0%
#[test]
fn nothing() {
    assert_eq!(percentage(0, 8), 0);
}

/// A zero total gives 0, without dividing by zero
#[test]
fn zero_total() {
    assert_eq!(percentage(3, 0), 0);
}

/// Large numbers do not overflow
#[test]
fn large_numbers() {
    assert_eq!(percentage(3_000_000_000, 4_000_000_000), 75);
}

/// An exact half rounds up
#[test]
fn half_rounds_up() {
    assert_eq!(percentage(29, 200), 15);
    assert_eq!(percentage(57, 200), 29);
    assert_eq!(percentage(1, 8), 13);
}
