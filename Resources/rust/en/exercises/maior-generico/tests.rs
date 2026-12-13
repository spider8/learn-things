use super::*;

/// With integers
#[test]
fn integers() {
    assert_eq!(largest(&[3, 9, 2]), Some(&9));
    assert_eq!(smallest(&[3, 9, 2]), Some(&2));
}

/// The largest and the smallest can be anywhere in the list
#[test]
fn positions() {
    assert_eq!(largest(&[8, 1, 3]), Some(&8));
    assert_eq!(smallest(&[4, 9, 1, 6]), Some(&1));
}

/// With negative numbers
#[test]
fn negatives() {
    assert_eq!(largest(&[-7, -3, -12]), Some(&-3));
    assert_eq!(smallest(&[-7, -3, -12]), Some(&-12));
}

/// With strings, in alphabetical order
#[test]
fn strings() {
    assert_eq!(largest(&["pear", "grape", "kiwi"]), Some(&"pear"));
    assert_eq!(smallest(&["pear", "grape", "kiwi"]), Some(&"grape"));
}

/// With floating-point numbers
#[test]
fn floats() {
    assert_eq!(largest(&[1.5, 0.25, 1.75]), Some(&1.75));
}

/// An empty list has no largest and no smallest
#[test]
fn empty() {
    assert_eq!(largest::<i32>(&[]), None);
    assert_eq!(smallest::<char>(&[]), None);
}
