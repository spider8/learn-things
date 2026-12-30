use super::*;

/// The mean of three grades
#[test]
fn simple_mean() {
    assert_eq!(mean(&[7.0, 8.0, 9.0]), Some(8.0));
}

/// No values, no mean
#[test]
fn empty_mean() {
    assert_eq!(mean(&[]), None);
}

/// With an odd count, the median is the middle one after sorting
#[test]
fn odd_median() {
    assert_eq!(median(&[9, 1, 5]), Some(5.0));
}

/// With an even count, it is the mean of the two in the middle
#[test]
fn even_median() {
    assert_eq!(median(&[5, 1, 4, 2]), Some(3.0));
    assert_eq!(median(&[1, 2]), Some(1.5));
}

/// No values, no median
#[test]
fn empty_median() {
    assert_eq!(median(&[]), None);
}

/// The original list keeps its order
#[test]
fn does_not_sort_the_original() {
    let grades = vec![3, 1, 2];
    median(&grades);
    assert_eq!(grades, vec![3, 1, 2]);
}

/// The median works at both limits of i32
#[test]
fn median_limits() {
    assert_eq!(median(&[i32::MAX, i32::MAX]), Some(i32::MAX as f64));
    assert_eq!(median(&[i32::MIN, i32::MIN]), Some(i32::MIN as f64));
    assert_eq!(median(&[i32::MIN, i32::MAX]), Some(-0.5));
}

/// A repeated value counts every time it appears
#[test]
fn repeated_values() {
    assert_eq!(median(&[9, 1, 1]), Some(1.0));
}
