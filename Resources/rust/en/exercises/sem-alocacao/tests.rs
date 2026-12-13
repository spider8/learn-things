use super::*;

/// Accent takes two bytes
#[test]
fn case_1() {
    assert_eq!(width("café:9:2"), 5);
}

/// Missing separator
#[test]
fn case_2() {
    assert_eq!(width("abc"), 3);
}

/// Leading separator
#[test]
fn case_3() {
    assert_eq!(width(":abc"), 0);
}
