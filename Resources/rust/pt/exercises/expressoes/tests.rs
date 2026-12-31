use super::*;

/// A área de 3 por 4 é 12
#[test]
fn area_three_by_four() {
    assert_eq!(rectangle_area(3, 4), 12);
}

/// Um lado zero dá área zero
#[test]
fn area_with_zero_side() {
    assert_eq!(rectangle_area(0, 9), 0);
}

/// O quadrado de −5 é 25
#[test]
fn square_of_negative() {
    assert_eq!(square(-5), 25);
}

/// O quadrado de um milhão cabe num i64
#[test]
fn large_square() {
    assert_eq!(square(1_000_000), 1_000_000_000_000);
}
