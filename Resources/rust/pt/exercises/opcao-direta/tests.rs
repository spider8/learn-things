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

/// Perto do limite, a soma para em 10
#[test]
fn caso_4() {
    for (nota, esperado) in [(7, 9), (8, 10), (9, 10), (10, 10)] {
        assert_eq!(bonus(Some(nota)), Some(esperado), "nota = {nota}");
    }
}

/// Limite sem estouro
#[test]
fn caso_3() {
    assert_eq!(bonus(Some(255)), Some(10));
}
