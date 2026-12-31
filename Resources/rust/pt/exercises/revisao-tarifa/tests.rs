use super::*;

/// Sem viagem
#[test]
fn case_1() {
    assert_eq!(fare(0), (0, 0));
}

/// Tarifa mínima
#[test]
fn case_2() {
    assert_eq!(fare(1), (300, 0));
    assert_eq!(fare(5), (300, 0));
}

/// Só o excedente paga adicional
#[test]
fn case_3() {
    assert_eq!(fare(8), (540, 3));
}

/// Uma viagem longa
#[test]
fn case_4() {
    assert_eq!(fare(1000), (79_900, 995));
}
