use super::*;

/// Inclui negativos e zero
#[test]
fn case_1() {
    assert_eq!(evens(-2, 2), 3);
}

/// Um só número par
#[test]
fn case_2() {
    assert_eq!(evens(8, 8), 1);
}

/// Intervalo invertido
#[test]
fn case_3() {
    assert_eq!(evens(4, 2), 0);
}

/// Limite de i16
#[test]
fn case_4() {
    assert_eq!(evens(32766, 32767), 1);
}
