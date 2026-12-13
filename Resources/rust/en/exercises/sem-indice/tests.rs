use super::*;

/// Adds only the even numbers
#[test]
fn evens() {
    assert_eq!(sum_of_evens(&[3, 8, 5, 2]), 10);
    assert_eq!(sum_of_evens(&[1, 3]), 0);
}

/// Doubles each item in place
#[test]
fn doubles() {
    let mut v = vec![1, -2, 3];
    double_all(&mut v);
    assert_eq!(v, vec![2, -4, 6]);
}

/// The largest of a list
#[test]
fn largest_of_many() {
    assert_eq!(largest(&[3, 8, 5, 2]), Some(8));
    assert_eq!(largest(&[-5, -1, -9]), Some(-1));
}

/// An empty list has no largest
#[test]
fn largest_empty() {
    assert_eq!(largest(&[]), None);
}
