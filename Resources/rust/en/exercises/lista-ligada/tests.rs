use super::*;

/// from_slice builds the list in the same order
#[test]
fn builds() {
    assert_eq!(from_slice(&[1, 2]), Item(1, Box::new(Item(2, Box::new(End)))));
}

/// An empty list is just End
#[test]
fn empty() {
    assert_eq!(from_slice(&[]), End);
    assert_eq!(length(&End), 0);
    assert_eq!(sum(&End), 0);
}

/// Length and sum
#[test]
fn totals() {
    let list = from_slice(&[4, 8, 15, 16]);
    assert_eq!(length(&list), 4);
    assert_eq!(sum(&list), 43);
}

/// Negative numbers too
#[test]
fn negatives() {
    assert_eq!(sum(&from_slice(&[-5, 2])), -3);
}
