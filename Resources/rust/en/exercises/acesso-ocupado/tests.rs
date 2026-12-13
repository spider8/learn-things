use super::*;

/// Another owner sees the write
#[test]
fn case_1() {
    let v = Rc::new(RefCell::new(vec![1]));
    let a = Rc::clone(&v);
    assert!(attempt(&a, 2));
    assert_eq!(*v.borrow(), [1, 2]);
}

/// Active read
#[test]
fn case_2() {
    let v = Rc::new(RefCell::new(vec![1]));
    let r = v.borrow();
    assert!(!attempt(&v, 5));
    assert_eq!(*r, [1]);
}

/// Active write
#[test]
fn case_3() {
    let v = Rc::new(RefCell::new(vec![]));
    let w = v.borrow_mut();
    assert!(!attempt(&v, 5));
    assert!(w.is_empty());
}
