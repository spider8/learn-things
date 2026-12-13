use super::*;

/// Primeiro item
#[test]
fn caso_1() {
    assert_eq!(anexar(&RefCell::new(vec![]), 7), 1);
}

/// Acrescenta sem apagar
#[test]
fn caso_2() {
    let v = RefCell::new(vec![1]);
    assert_eq!(anexar(&v, 2), 2);
    assert_eq!(*v.borrow(), [1, 2]);
}
