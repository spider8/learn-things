use super::*;

/// An even number is divided by 2
#[test]
fn even_halves() {
    assert_eq!(next(6), 3);
    assert_eq!(next(16), 8);
}

/// An odd number becomes 3n + 1
#[test]
fn odd_triples() {
    assert_eq!(next(3), 10);
    assert_eq!(next(1), 4);
}

/// 1 is already there: zero steps
#[test]
fn one_is_done() {
    assert_eq!(steps(1), 0);
}

/// 6 takes 8 steps
#[test]
fn six() {
    assert_eq!(steps(6), 8);
}

/// 27 takes 111 steps and goes above 9,000 on the way
#[test]
fn twenty_seven() {
    assert_eq!(steps(27), 111);
}
