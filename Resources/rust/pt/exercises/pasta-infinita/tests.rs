use super::*;

/// Uma pasta sozinha
#[test]
fn sozinha() {
    let p = Pasta { nome: String::from("docs"), dentro: None };
    assert_eq!(caminho(&p), "docs");
}

/// Pastas dentro de pastas
#[test]
fn aninhadas() {
    let ferias = Pasta { nome: String::from("férias"), dentro: None };
    let anos = Pasta { nome: String::from("2026"), dentro: Some(Box::new(ferias)) };
    let fotos = Pasta { nome: String::from("fotos"), dentro: Some(Box::new(anos)) };
    assert_eq!(caminho(&fotos), "fotos/2026/férias");
}
