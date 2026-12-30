use super::*;

/// Adds up every item
#[test]
fn sums_everything() {
    assert_eq!(sum(&[3, 7, 9, 4, 10]), 33);
}

/// The sum of an empty slice is zero
#[test]
fn empty_sum() {
    assert_eq!(sum(&[]), 0);
}

/// Drops the first and the last
#[test]
fn drops_the_ends() {
    assert_eq!(without_ends(&[3, 7, 9, 4, 10]), &[7, 9, 4]);
}

/// With two items or fewer, nothing is left
#[test]
fn short_ones() {
    assert_eq!(without_ends(&[1, 2]), &[] as &[i32]);
    assert_eq!(without_ends(&[5]), &[] as &[i32]);
    assert_eq!(without_ends(&[]), &[] as &[i32]);
}

/// Works with a Vec and with a piece
#[test]
fn with_vec() {
    let list = vec![1, 2, 3, 4];
    assert_eq!(sum(without_ends(&list)), 5);
    assert_eq!(sum(&list[2..]), 7);
}

/// With three items, the middle one is left
#[test]
fn three_items() {
    assert_eq!(without_ends(&[1, 2, 3]), &[2]);
}
