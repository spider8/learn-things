use super::*;

/// Outro dono observa a escrita
#[test]
fn case_1() {
    let v = Rc::new(RefCell::new(vec![1]));
    let a = Rc::clone(&v);
    assert!(attempt(&a, 2));
    assert_eq!(*v.borrow(), [1, 2]);
}

/// Leitura em curso
#[test]
fn case_2() {
    let v = Rc::new(RefCell::new(vec![1]));
    let r = v.borrow();
    assert!(!attempt(&v, 5));
    assert_eq!(*r, [1]);
}

/// Escrita em curso
#[test]
fn case_3() {
    let v = Rc::new(RefCell::new(vec![]));
    let w = v.borrow_mut();
    assert!(!attempt(&v, 5));
    assert!(w.is_empty());
}
