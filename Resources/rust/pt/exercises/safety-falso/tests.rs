use super::*;

/// Divide nas duas partes, sem perder nenhum item
#[test]
fn divide() {
    let mut v = [10, 20, 30];
    let (esq, dir) = dividir(&mut v, 1).unwrap();
    esq[0] += 1;
    dir[1] += 5;
    assert_eq!(v, [11, 20, 35]);
}

/// Pedir todos deixa o resto vazio
#[test]
fn resto_vazio() {
    let mut v = [10, 20, 30];
    assert_eq!(dividir(&mut v, 3).map(|(esq, dir)| (esq.len(), dir.len())), Some((3, 0)));
    assert_eq!(dividir(&mut v, 0).map(|(esq, dir)| (esq.len(), dir.len())), Some((0, 3)));
}

/// Pedir mais do que há devolve None
#[test]
fn passa_do_fim() {
    let mut v = [10, 20, 30];
    assert!(dividir(&mut v, 4).is_none());
    assert!(dividir(&mut v, usize::MAX).is_none());
}
