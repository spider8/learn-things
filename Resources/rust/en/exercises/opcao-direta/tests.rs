use super::*;

/// Missing grade
#[test]
fn case_1() {
    assert_eq!(bonus(None), None);
}

/// Zero is a grade
#[test]
fn case_2() {
    assert_eq!(bonus(Some(0)), Some(2));
}

/// Cap without overflow
#[test]
fn case_3() {
    assert_eq!(bonus(Some(255)), Some(10));
}
