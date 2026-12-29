use super::*;

/// Splits into both parts without losing an item
#[test]
fn splits() {
    let mut v = [10, 20, 30];
    let (left, right) = split(&mut v, 1).unwrap();
    left[0] += 1;
    right[1] += 5;
    assert_eq!(v, [11, 20, 35]);
}

/// Asking for all of them leaves the rest empty
#[test]
fn empty_rest() {
    let mut v = [10, 20, 30];
    assert_eq!(split(&mut v, 3).map(|(left, right)| (left.len(), right.len())), Some((3, 0)));
    assert_eq!(split(&mut v, 0).map(|(left, right)| (left.len(), right.len())), Some((0, 3)));
}

/// Asking for more than there is returns None
#[test]
fn past_the_end() {
    let mut v = [10, 20, 30];
    assert!(split(&mut v, 4).is_none());
    assert!(split(&mut v, usize::MAX).is_none());
}
