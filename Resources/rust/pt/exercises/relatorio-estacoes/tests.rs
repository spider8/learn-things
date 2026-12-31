use super::*;

/// Agrupa, ignora brancas e ordena
#[test]
fn case_1() {
    assert_eq!(report("Sol, 12\n   \nLua,-3\nSol,8"), Ok(vec![("Lua".into(), -3), ("Sol".into(), 20)]));
}

/// Texto vazio ou só espaços
#[test]
fn case_2() {
    assert_eq!(report(" \n\n\t "), Ok(vec![]));
}

/// Linha inválida após brancas mantém o número real
#[test]
fn case_3() {
    assert_eq!(report("Sol,1\n\n  \nruim"), Err(4));
}

/// Primeira linha inválida vence
#[test]
fn case_4() {
    assert_eq!(report("Sol,1\n ,2\nLua,x"), Err(2));
}

/// Soma sem estouro de i32
#[test]
fn case_5() {
    assert_eq!(report("Sol,2147483647\nSol,1"), Ok(vec![("Sol".into(), 2_147_483_648)]));
}

/// Muitas estações saem em ordem alfabética
#[test]
fn case_6() {
    let text = ["Terra", "Sol", "Marte", "Lua", "Vênus", "Ceres", "Io", "Titã"].map(|n| format!("{n},1")).join("\n");
    let output: Vec<String> = report(&text).unwrap().into_iter().map(|(n, _)| n).collect();
    assert_eq!(output, ["Ceres", "Io", "Lua", "Marte", "Sol", "Terra", "Titã", "Vênus"]);
}

/// Um número que não se lê também é linha inválida
#[test]
fn case_7() {
    assert_eq!(report("Sol,1\nMarte,x"), Err(2));
    assert_eq!(report("Marte,3000000000"), Err(1));
}
