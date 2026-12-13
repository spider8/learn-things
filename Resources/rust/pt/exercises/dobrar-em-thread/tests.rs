use super::*;

/// O ID pertence à thread criada
#[test]
fn caso_1() {
    let h = dobrar(vec![1]);
    let id = h.thread().id();
    assert_ne!(id, thread::current().id());
    assert_eq!(h.join().unwrap().0, id);
}

/// Dobra valores extremos na ordem
#[test]
fn caso_2() {
    assert_eq!(dobrar(vec![-2, i32::MAX, 0]).join().unwrap().1, [-4, 4294967294_i64, 0]);
}

/// Vetor vazio
#[test]
fn caso_3() {
    assert!(dobrar(vec![]).join().unwrap().1.is_empty());
}
