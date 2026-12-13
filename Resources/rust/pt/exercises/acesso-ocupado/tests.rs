use super::*;

/// Outro dono observa a escrita
#[test]
fn caso_1() {
    let v = Rc::new(RefCell::new(vec![1]));
    let a = Rc::clone(&v);
    assert!(tentar(&a, 2));
    assert_eq!(*v.borrow(), [1, 2]);
}

/// Leitura em curso
#[test]
fn caso_2() {
    let v = Rc::new(RefCell::new(vec![1]));
    let r = v.borrow();
    assert!(!tentar(&v, 5));
    assert_eq!(*r, [1]);
}

/// Escrita em curso
#[test]
fn caso_3() {
    let v = Rc::new(RefCell::new(vec![]));
    let w = v.borrow_mut();
    assert!(!tentar(&v, 5));
    assert!(w.is_empty());
}
