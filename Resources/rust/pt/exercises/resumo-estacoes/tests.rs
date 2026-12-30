use super::*;

/// Filtra na ordem e escolhe o maior
#[test]
fn caso_1() {
    assert_eq!(resumo(&[("C", 5), ("A", 20), ("B", 100)], 0, 20), (vec!["C: 5".into(), "A: 20".into()], Some("A")));
}

/// Empate preserva a primeira estação
#[test]
fn caso_2() {
    assert_eq!(resumo(&[("A", 8), ("B", 8)], 0, 10), (vec!["A: 8".into(), "B: 8".into()], Some("A")));
}

/// Funciona com totais negativos
#[test]
fn caso_3() {
    assert_eq!(resumo(&[("A", -5), ("B", -2)], -10, -1), (vec!["A: -5".into(), "B: -2".into()], Some("B")));
}

/// Nenhuma classificada
#[test]
fn caso_4() {
    assert_eq!(resumo(&[("A", 50)], 0, 10), (Vec::<String>::new(), None));
}

/// As duas pontas da faixa entram
#[test]
fn caso_5() {
    assert_eq!(resumo(&[("A", 0), ("B", 10)], 0, 10), (vec!["A: 0".into(), "B: 10".into()], Some("B")));
}

/// Uma estação sozinha, exatamente no mínimo, é a maior
#[test]
fn caso_6() {
    assert_eq!(resumo(&[("A", 0), ("B", 50)], 0, 10), (vec!["A: 0".into()], Some("A")));
}
