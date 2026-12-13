use super::*;

/// Turning up in the middle of the range adds the step
#[test]
fn turns_up_normally() {
    assert_eq!(turn_up(100, 20), 120);
}

/// Turning up near the maximum stops at 255
#[test]
fn turns_up_to_the_maximum() {
    assert_eq!(turn_up(250, 10), 255);
}

/// Turning down in the middle of the range subtracts the step
#[test]
fn turns_down_normally() {
    assert_eq!(turn_down(100, 20), 80);
}

/// Turning down near zero stops at 0
#[test]
fn turns_down_to_zero() {
    assert_eq!(turn_down(5, 10), 0);
}

/// The color after 7 is 8
#[test]
fn next_color_normal() {
    assert_eq!(next_color(7), 8);
}

/// After color 255 comes 0
#[test]
fn color_wraps_around() {
    assert_eq!(next_color(255), 0);
}
