use super::*;

/// Uma divisão comum dá Some, com a parte inteira
#[test]
fn divides() {
    assert_eq!(divide(10, 3), Some(3));
    assert_eq!(divide(-8, 2), Some(-4));
}

/// Dividir por zero dá None, sem pânico
#[test]
fn by_zero() {
    assert_eq!(divide(1, 0), None);
}

/// Somar dois valores presentes
#[test]
fn sum_present() {
    assert_eq!(add(Some(5), Some(3)), Some(8));
}

/// Se falta um, a soma também falta
#[test]
fn sum_with_missing() {
    assert_eq!(add(Some(5), None), None);
    assert_eq!(add(None, Some(3)), None);
    assert_eq!(add(None, None), None);
}

/// or_zero troca a falta por zero
#[test]
fn zero() {
    assert_eq!(or_zero(Some(7)), 7);
    assert_eq!(or_zero(None), 0);
}
