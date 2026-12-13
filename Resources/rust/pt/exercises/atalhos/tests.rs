use super::*;

/// Mantém a alocação original
#[test]
fn caso_1() {
    let a = Rc::new(4);
    let v = ativos(&[Rc::downgrade(&a)]);
    assert_eq!(v.len(), 1);
    assert!(Rc::ptr_eq(&a, &v[0]));
}

/// Ignora o item expirado e mantém repetições
#[test]
fn caso_2() {
    let a = Rc::new(2);
    let b = Rc::new(1);
    let old = Rc::downgrade(&Rc::new(8));
    assert_eq!(ativos(&[Rc::downgrade(&a), old, Rc::downgrade(&b), Rc::downgrade(&a)]), vec![a.clone(), b, a]);
}

/// Nenhum dono
#[test]
fn caso_3() {
    assert!(ativos(&[Weak::new()]).is_empty());
}
