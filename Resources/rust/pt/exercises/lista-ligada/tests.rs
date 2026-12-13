use super::*;

/// de monta a lista na mesma ordem
#[test]
fn monta() {
    assert_eq!(de(&[1, 2]), Item(1, Box::new(Item(2, Box::new(Fim)))));
}

/// Uma lista vazia é só o Fim
#[test]
fn vazia() {
    assert_eq!(de(&[]), Fim);
    assert_eq!(tamanho(&Fim), 0);
    assert_eq!(soma(&Fim), 0);
}

/// Tamanho e soma
#[test]
fn contas() {
    let lista = de(&[4, 8, 15, 16]);
    assert_eq!(tamanho(&lista), 4);
    assert_eq!(soma(&lista), 43);
}

/// Também com negativos
#[test]
fn negativos() {
    assert_eq!(soma(&de(&[-5, 2])), -3);
}
