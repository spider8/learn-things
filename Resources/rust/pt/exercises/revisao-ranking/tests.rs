use super::*;

/// Empate no topo
#[test]
fn case_1() {
    assert_eq!(leader(&[("A", 6), ("B", 9), ("C", 9)], 5), Some("B"));
}

/// Mínimo inclusivo
#[test]
fn case_2() {
    assert_eq!(leader(&[("A", 6)], 6), Some("A"));
}

/// Nenhum classificado
#[test]
fn case_3() {
    assert_eq!(leader(&[], 1), None);
    assert_eq!(leader(&[("A", 5)], 6), None);
}

/// Com o mínimo em zero, quem fez zero também entra
#[test]
fn case_4() {
    assert_eq!(leader(&[("A", 0), ("B", 0)], 0), Some("A"));
}
