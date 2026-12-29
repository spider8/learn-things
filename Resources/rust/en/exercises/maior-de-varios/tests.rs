use super::*;

/// A single value is the largest of them
#[test]
fn single_value() {
    assert_eq!(largest!(7), 7);
}

/// The largest can be anywhere in the list
#[test]
fn any_position() {
    assert_eq!(largest!(9, 3, 4), 9);
    assert_eq!(largest!(3, 9, 4), 9);
    assert_eq!(largest!(3, 4, 9), 9);
}

/// All-negative lists have a largest too
#[test]
fn negatives() {
    assert_eq!(largest!(-5, -2, -8), -2);
}

/// Each argument is computed only once
#[test]
fn computes_once() {
    let mut calls = 0;
    let mut count = |n: i32| {
        calls += 1;
        n
    };
    assert_eq!(largest!(count(1), count(3), count(2)), 3);
    assert_eq!(calls, 3);
}
