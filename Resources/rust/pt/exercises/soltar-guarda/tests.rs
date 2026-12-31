use super::*;

/// Primeiro item
#[test]
fn case_1() {
    assert_eq!(append(&RefCell::new(vec![]), 7), 1);
}

/// Acrescenta sem apagar
#[test]
fn case_2() {
    let v = RefCell::new(vec![1]);
    assert_eq!(append(&v, 2), 2);
    assert_eq!(*v.borrow(), [1, 2]);
}
