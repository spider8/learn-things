use super::*;

/// Sem nota
#[test]
fn caso_1() {
    assert_eq!(bonus(None), None);
}

/// Zero também é nota
#[test]
fn caso_2() {
    assert_eq!(bonus(Some(0)), Some(2));
}

/// Limite sem estouro
#[test]
fn caso_3() {
    assert_eq!(bonus(Some(255)), Some(10));
}
