use super::*;

/// Sem viagem
#[test]
fn caso_1() {
    assert_eq!(tarifa(0), (0, 0));
}

/// Tarifa mínima
#[test]
fn caso_2() {
    assert_eq!(tarifa(1), (300, 0));
    assert_eq!(tarifa(5), (300, 0));
}

/// Só o excedente paga adicional
#[test]
fn caso_3() {
    assert_eq!(tarifa(8), (540, 3));
}

/// Uma viagem longa
#[test]
fn caso_4() {
    assert_eq!(tarifa(1000), (79_900, 995));
}
