use super::*;

/// First item
#[test]
fn case_1() {
    assert_eq!(append(&RefCell::new(vec![]), 7), 1);
}

/// Appends without clearing
#[test]
fn case_2() {
    let v = RefCell::new(vec![1]);
    assert_eq!(append(&v, 2), 2);
    assert_eq!(*v.borrow(), [1, 2]);
}
