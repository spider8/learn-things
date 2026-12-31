#[allow(unused_imports)] // a macro chega aqui sem o import; uma função que ela chame, não
use super::*;

/// Cria mapa vazio e mapa com múltiplos itens
#[test]
fn case_1() {
    let empty: std::collections::HashMap<&str, i32> = map!();
    assert!(empty.is_empty());
    let grades: std::collections::HashMap<&str, i32> = map! { "Ana" => 9, "Bia" => 10 };
    assert_eq!(grades.len(), 2);
    assert_eq!(grades["Ana"], 9);
    assert_eq!(grades["Bia"], 10);
}

/// Aceita vírgula final e expressões como valor
#[test]
fn case_2() {
    let x = 4;
    let m: std::collections::HashMap<i32, i32> = map! {
        1 => x + 1,
        2 => x * 2,
    };
    assert_eq!(m[&1], 5);
    assert_eq!(m[&2], 8);
}
