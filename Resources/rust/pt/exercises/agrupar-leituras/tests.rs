use super::*;

/// Agrupa repetições e ordena pelo nome
#[test]
fn case_1() {
    assert_eq!(group(&[("Sol", 12), ("Lua", -3), ("Sol", 8)]), vec![("Lua".into(), -3), ("Sol".into(), 20)]);
}

/// Entrada vazia
#[test]
fn case_2() {
    assert!(group(&[]).is_empty());
}

/// Soma além de i32::MAX sem estouro
#[test]
fn case_3() {
    assert_eq!(group(&[("Sol", i32::MAX), ("Sol", 1)]), vec![("Sol".into(), i64::from(i32::MAX) + 1)]);
}

/// Muitas estações saem em ordem alfabética, e não na ordem de chegada
#[test]
fn case_4() {
    let names = ["Terra", "Sol", "Marte", "Lua", "Vênus", "Ceres", "Io", "Titã"];
    let readings: Vec<(&str, i32)> = names.iter().map(|n| (*n, 1)).collect();
    let output: Vec<String> = group(&readings).into_iter().map(|(n, _)| n).collect();
    assert_eq!(output, ["Ceres", "Io", "Lua", "Marte", "Sol", "Terra", "Titã", "Vênus"]);
}
