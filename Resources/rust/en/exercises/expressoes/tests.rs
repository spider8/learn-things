use super::*;

/// The area of 3 by 4 is 12
#[test]
fn area_three_by_four() {
    assert_eq!(rectangle_area(3, 4), 12);
}

/// A zero side gives zero area
#[test]
fn area_with_zero_side() {
    assert_eq!(rectangle_area(0, 9), 0);
}

/// The square of −5 is 25
#[test]
fn square_of_negative() {
    assert_eq!(square(-5), 25);
}

/// The square of a million fits in an i64
#[test]
fn large_square() {
    assert_eq!(square(1_000_000), 1_000_000_000_000);
}
