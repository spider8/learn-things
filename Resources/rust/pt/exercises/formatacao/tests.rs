use super::*;

/// Monta a ficha da Ana
#[test]
fn ficha_da_ana() {
    assert_eq!(ficha("Ana", 31, 1.68), "Ana, 31 anos, 1.68 m");
}

/// A altura sempre tem duas casas decimais
#[test]
fn altura_com_duas_casas() {
    assert_eq!(ficha("Caio", 9, 1.3), "Caio, 9 anos, 1.30 m");
    assert_eq!(ficha("Leo", 40, 1.756), "Leo, 40 anos, 1.76 m");
}

/// Alinha um texto curto à direita em 8 colunas
#[test]
fn coluna_alinha_a_direita() {
    assert_eq!(coluna("Rust"), "[    Rust]");
}

/// Um texto de 8 caracteres ocupa a coluna inteira
#[test]
fn coluna_cheia() {
    assert_eq!(coluna("compilar"), "[compilar]");
}

/// Uma letra com acento ocupa uma coluna só
#[test]
fn coluna_com_acentos() {
    assert_eq!(coluna("maçã"), "[    maçã]");
}
