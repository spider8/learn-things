use super::*;

/// Uma divisão comum dá Some, com a parte inteira
#[test]
fn divide() {
    assert_eq!(dividir(10, 3), Some(3));
    assert_eq!(dividir(-8, 2), Some(-4));
}

/// Dividir por zero dá None, sem pânico
#[test]
fn por_zero() {
    assert_eq!(dividir(1, 0), None);
}

/// Somar dois valores presentes
#[test]
fn soma_presentes() {
    assert_eq!(somar(Some(5), Some(3)), Some(8));
}

/// Se falta um, a soma também falta
#[test]
fn soma_com_falta() {
    assert_eq!(somar(Some(5), None), None);
    assert_eq!(somar(None, Some(3)), None);
    assert_eq!(somar(None, None), None);
}

/// ou_zero troca a falta por zero
#[test]
fn zero() {
    assert_eq!(ou_zero(Some(7)), 7);
    assert_eq!(ou_zero(None), 0);
}
