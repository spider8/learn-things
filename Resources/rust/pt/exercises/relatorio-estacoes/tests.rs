use super::*;

/// Agrupa, ignora brancas e ordena
#[test]
fn caso_1() {
    assert_eq!(relatorio("Sol, 12\n   \nLua,-3\nSol,8"), Ok(vec![("Lua".into(), -3), ("Sol".into(), 20)]));
}

/// Texto vazio ou só espaços
#[test]
fn caso_2() {
    assert_eq!(relatorio(" \n\n\t "), Ok(vec![]));
}

/// Linha inválida após brancas mantém o número real
#[test]
fn caso_3() {
    assert_eq!(relatorio("Sol,1\n\n  \nruim"), Err(4));
}

/// Primeira linha inválida vence
#[test]
fn caso_4() {
    assert_eq!(relatorio("Sol,1\n ,2\nLua,x"), Err(2));
}

/// Soma sem estouro de i32
#[test]
fn caso_5() {
    assert_eq!(relatorio("Sol,2147483647\nSol,1"), Ok(vec![("Sol".into(), 2_147_483_648)]));
}

/// Muitas estações saem em ordem alfabética
#[test]
fn caso_6() {
    let texto = ["Terra", "Sol", "Marte", "Lua", "Vênus", "Ceres", "Io", "Titã"].map(|n| format!("{n},1")).join("\n");
    let saida: Vec<String> = relatorio(&texto).unwrap().into_iter().map(|(n, _)| n).collect();
    assert_eq!(saida, ["Ceres", "Io", "Lua", "Marte", "Sol", "Terra", "Titã", "Vênus"]);
}

/// Um número que não se lê também é linha inválida
#[test]
fn caso_7() {
    assert_eq!(relatorio("Sol,1\nMarte,x"), Err(2));
    assert_eq!(relatorio("Marte,3000000000"), Err(1));
}
