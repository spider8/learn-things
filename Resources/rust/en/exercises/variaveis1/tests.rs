use super::*;

/// Counting to 3 gives 3
#[test]
fn counts_to_three() {
    assert_eq!(count_to(3), 3);
}

/// Counting to 0 gives 0
#[test]
fn counts_to_zero() {
    assert_eq!(count_to(0), 0);
}

/// Counting to 1000 gives 1000
#[test]
fn counts_to_a_thousand() {
    assert_eq!(count_to(1000), 1000);
}
