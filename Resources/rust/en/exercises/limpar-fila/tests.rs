use super::*;

/// Keeps order and original spaces
#[test]
fn case_1() {
    let mut v = vec![" A ".into(), "\t".into(), "".into(), "B".into()];
    clean(&mut v);
    assert_eq!(v, [" A ", "B"]);
}

/// Only whitespace
#[test]
fn case_2() {
    let mut v = vec!["  ".into()];
    clean(&mut v);
    assert!(v.is_empty());
}
