use super::*;

/// Agrupa repetições e ordena pelo nome
#[test]
fn caso_1() {
    assert_eq!(agrupar(&[("Sol", 12), ("Lua", -3), ("Sol", 8)]), vec![("Lua".into(), -3), ("Sol".into(), 20)]);
}

/// Entrada vazia
#[test]
fn caso_2() {
    assert!(agrupar(&[]).is_empty());
}

/// Soma além de i32::MAX sem estouro
#[test]
fn caso_3() {
    assert_eq!(agrupar(&[("Sol", i32::MAX), ("Sol", 1)]), vec![("Sol".into(), i64::from(i32::MAX) + 1)]);
}

/// Muitas estações saem em ordem alfabética, e não na ordem de chegada
#[test]
fn caso_4() {
    let nomes = ["Terra", "Sol", "Marte", "Lua", "Vênus", "Ceres", "Io", "Titã"];
    let leituras: Vec<(&str, i32)> = nomes.iter().map(|n| (*n, 1)).collect();
    let saida: Vec<String> = agrupar(&leituras).into_iter().map(|(n, _)| n).collect();
    assert_eq!(saida, ["Ceres", "Io", "Lua", "Marte", "Sol", "Terra", "Titã", "Vênus"]);
}
