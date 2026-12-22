#[allow(unused_imports)] // a macro chega aqui sem o import; uma função que ela chame, não
use super::*;

/// Cria mapa vazio e mapa com múltiplos itens
#[test]
fn caso_1() {
    let vazio: std::collections::HashMap<&str, i32> = mapa!();
    assert!(vazio.is_empty());
    let notas: std::collections::HashMap<&str, i32> = mapa! { "Ana" => 9, "Bia" => 10 };
    assert_eq!(notas.len(), 2);
    assert_eq!(notas["Ana"], 9);
    assert_eq!(notas["Bia"], 10);
}

/// Aceita vírgula final e expressões como valor
#[test]
fn caso_2() {
    let x = 4;
    let m: std::collections::HashMap<i32, i32> = mapa! {
        1 => x + 1,
        2 => x * 2,
    };
    assert_eq!(m[&1], 5);
    assert_eq!(m[&2], 8);
}
