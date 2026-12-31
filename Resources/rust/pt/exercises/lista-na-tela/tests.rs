use super::*;

/// Os itens saem separados por vírgula
#[test]
fn separated_by_commas() {
    assert_eq!(show(vec![String::from("pão"), String::from("leite")]), "pão, leite");
}

/// Um item só não tem vírgula
#[test]
fn one_item() {
    assert_eq!(show(vec![String::from("pão")]), "pão");
}

/// Sem itens, avisa que está vazia
#[test]
fn no_items() {
    assert_eq!(show(Vec::new()), "(vazia)");
}
