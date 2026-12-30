use super::*;

/// Conta linhas, caracteres, palavras e ranking
#[test]
fn caso_1() {
    let r = analisar("Rust, rust!\nCódigo limpo — rust.", 2);
    assert_eq!(r.linhas, 2);
    assert_eq!(r.caracteres, 32);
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

/// Um empate sai em ordem alfabética, e não na ordem do mapa
#[test]
fn caso_4() {
    let r = analisar("uva pera figo caju kiwi manga limão romã", 8);
    let palavras: Vec<&str> = r.principais.iter().map(|(p, _)| p.as_str()).collect();
    assert_eq!(palavras, ["caju", "figo", "kiwi", "limão", "manga", "pera", "romã", "uva"]);
}

/// A pontuação só sai das pontas da palavra
#[test]
fn caso_5() {
    let r = analisar("(bem-vindo) bem-vindo!", 5);
    assert_eq!(r.palavras, 2);
    assert_eq!(r.principais, vec![("bem-vindo".into(), 2)]);
}

/// Algarismos fazem parte da palavra
#[test]
fn caso_6() {
    let r = analisar("Rust 2024: (2024) rust 3D", 2);
    assert_eq!(r.palavras, 5);
    assert_eq!(r.principais, vec![("2024".into(), 2), ("rust".into(), 2)]);
}
