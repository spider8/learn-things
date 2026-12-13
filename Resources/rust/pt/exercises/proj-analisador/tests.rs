use super::*;

/// Conta linhas, caracteres, palavras e ranking
#[test]
fn caso_1() {
    let r = analisar("Rust, rust!\nCódigo limpo — rust.", 2);
    assert_eq!(r.linhas, 2);
    assert_eq!(r.palavras, 5);
    assert_eq!(r.principais, vec![("rust".into(), 3), ("código".into(), 1)]);
}

/// Dobra maiúsculas acentuadas em Unicode
#[test]
fn caso_2() {
    let r = analisar("ÁGUA água! Época época", 3);
    assert_eq!(r.palavras, 4);
    assert_eq!(r.principais, vec![("água".into(), 2), ("época".into(), 2)]);
}

/// Texto vazio e top zero
#[test]
fn caso_3() {
    let r = analisar("", 5);
    assert_eq!(r, RelatorioTexto { linhas: 0, palavras: 0, caracteres: 0, principais: vec![] });
    let r2 = analisar("a b c", 0);
    assert_eq!(r2.palavras, 3);
    assert!(r2.principais.is_empty());
}
