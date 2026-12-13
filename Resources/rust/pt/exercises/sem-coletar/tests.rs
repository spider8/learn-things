use super::*;

/// Preserva a ordem
#[test]
fn caso_1() {
    assert_eq!(primeiro(&[1, -14, 7]), Some(-14));
}

/// Zero
#[test]
fn caso_2() {
    assert_eq!(primeiro(&[0, 7]), Some(0));
}

/// Sem resultado
#[test]
fn caso_3() {
    assert_eq!(primeiro(&[1, 2]), None);
}
