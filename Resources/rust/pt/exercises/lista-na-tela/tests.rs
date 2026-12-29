use super::*;

/// Os itens saem separados por vírgula
#[test]
fn separa_por_virgula() {
    assert_eq!(mostrar(vec![String::from("pão"), String::from("leite")]), "pão, leite");
}

/// Um item só não tem vírgula
#[test]
fn um_item() {
    assert_eq!(mostrar(vec![String::from("pão")]), "pão");
}

/// Sem itens, avisa que está vazia
#[test]
fn sem_itens() {
    assert_eq!(mostrar(Vec::new()), "(vazia)");
}
