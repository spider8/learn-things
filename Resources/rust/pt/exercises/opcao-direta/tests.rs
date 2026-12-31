use super::*;

/// Sem nota
#[test]
fn case_1() {
    assert_eq!(bonus(None), None);
}

/// Zero também é nota
#[test]
fn case_2() {
    assert_eq!(bonus(Some(0)), Some(2));
}

/// Perto do limite, a soma para em 10
#[test]
fn case_4() {
    for (grade, expected) in [(7, 9), (8, 10), (9, 10), (10, 10)] {
        assert_eq!(bonus(Some(grade)), Some(expected), "nota = {grade}");
    }
}

/// Limite sem estouro
#[test]
fn case_3() {
    assert_eq!(bonus(Some(255)), Some(10));
}
