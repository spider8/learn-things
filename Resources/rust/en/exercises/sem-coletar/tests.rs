use super::*;

/// Keeps input order
#[test]
fn case_1() {
    assert_eq!(first(&[1, -14, 7]), Some(-14));
    assert_eq!(first(&[21, 7, 35]), Some(21));
}

/// Zero
#[test]
fn case_2() {
    assert_eq!(first(&[0, 7]), Some(0));
}

/// No match
#[test]
fn case_3() {
    assert_eq!(first(&[1, 2]), None);
}
