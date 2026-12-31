use super::*;

/// Monta a ficha da Ana
#[test]
fn anas_profile() {
    assert_eq!(profile("Ana", 31, 1.68), "Ana, 31 anos, 1.68 m");
}

/// A altura sempre tem duas casas decimais
#[test]
fn height_with_two_decimals() {
    assert_eq!(profile("Caio", 9, 1.3), "Caio, 9 anos, 1.30 m");
    assert_eq!(profile("Leo", 40, 1.756), "Leo, 40 anos, 1.76 m");
}

/// Alinha um texto curto à direita em 8 colunas
#[test]
fn column_aligns_right() {
    assert_eq!(column("Rust"), "[    Rust]");
}

/// Um texto de 8 caracteres ocupa a coluna inteira
#[test]
fn full_column() {
    assert_eq!(column("compilar"), "[compilar]");
}

/// Uma letra com acento ocupa uma coluna só
#[test]
fn column_with_accents() {
    assert_eq!(column("maçã"), "[    maçã]");
}
