use super::*;

/// Empate no topo
#[test]
fn caso_1() {
    assert_eq!(lider(&[("A", 6), ("B", 9), ("C", 9)], 5), Some("B"));
}

/// Mínimo inclusivo
#[test]
fn caso_2() {
    assert_eq!(lider(&[("A", 6)], 6), Some("A"));
}

/// Nenhum classificado
#[test]
fn caso_3() {
    assert_eq!(lider(&[], 1), None);
    assert_eq!(lider(&[("A", 5)], 6), None);
}

/// Com o mínimo em zero, quem fez zero também entra
#[test]
fn caso_4() {
    assert_eq!(lider(&[("A", 0), ("B", 0)], 0), Some("A"));
}
