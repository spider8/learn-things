use super::*;

/// Three correct answers are worth 30 points
#[test]
fn three_correct() {
    assert_eq!(points(3), 30);
}

/// No correct answers are worth zero
#[test]
fn none_correct() {
    assert_eq!(points(0), 0);
}

/// A perfect score earns the bonus
#[test]
fn perfect_score_earns_bonus() {
    assert_eq!(points_with_bonus(8, 8), 85);
}

/// Missing one loses the bonus
#[test]
fn one_wrong_no_bonus() {
    assert_eq!(points_with_bonus(7, 8), 70);
}

/// The constants have the values from the description
#[test]
fn constants() {
    assert_eq!(POINTS_PER_ANSWER, 10);
    assert_eq!(PERFECT_BONUS, 5);
}
