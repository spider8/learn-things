use super::*;

/// De 5 a 1, de um em um
#[test]
fn de_um_em_um() {
    assert_eq!(Regressiva::new(5, 1).collect::<Vec<_>>(), vec![5, 4, 3, 2, 1]);
}

/// Com passo maior, para antes de passar do zero
#[test]
fn passo_maior() {
    assert_eq!(Regressiva::new(10, 3).collect::<Vec<_>>(), vec![10, 7, 4, 1]);
    assert_eq!(Regressiva::new(6, 2).collect::<Vec<_>>(), vec![6, 4, 2]);
}

/// Começando do zero, não tem nada
#[test]
fn do_zero() {
    assert_eq!(Regressiva::new(0, 1).next(), None);
}

/// Depois de acabar, continua acabado
#[test]
fn continua_acabado() {
    let mut r = Regressiva::new(1, 1);
    assert_eq!(r.next(), Some(1));
    assert_eq!(r.next(), None);
    assert_eq!(r.next(), None);
}

/// Os adaptadores funcionam de graça
#[test]
fn adaptadores() {
    let soma: u32 = Regressiva::new(4, 1).filter(|n| n % 2 == 0).sum();
    assert_eq!(soma, 6);
}
