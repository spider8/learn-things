use super::*;

/// Conta linhas, caracteres, palavras e ranking
#[test]
fn case_1() {
    let r = analyze("Rust, rust!\nCódigo limpo — rust.", 2);
    assert_eq!(r.lines, 2);
    assert_eq!(r.chars, 32);
    assert_eq!(r.words, 5);
    assert_eq!(r.top_words, vec![("rust".into(), 3), ("código".into(), 1)]);
}

/// Dobra maiúsculas acentuadas em Unicode
#[test]
fn case_2() {
    let r = analyze("ÁGUA água! Época época", 3);
    assert_eq!(r.words, 4);
    assert_eq!(r.top_words, vec![("água".into(), 2), ("época".into(), 2)]);
}

/// Texto vazio e top zero
#[test]
fn case_3() {
    let r = analyze("", 5);
    assert_eq!(r, TextReport { lines: 0, words: 0, chars: 0, top_words: vec![] });
    let r2 = analyze("a b c", 0);
    assert_eq!(r2.words, 3);
    assert!(r2.top_words.is_empty());
}

/// Um empate sai em ordem alfabética, e não na ordem do mapa
#[test]
fn case_4() {
    let r = analyze("uva pera figo caju kiwi manga limão romã", 8);
    let words: Vec<&str> = r.top_words.iter().map(|(w, _)| w.as_str()).collect();
    assert_eq!(words, ["caju", "figo", "kiwi", "limão", "manga", "pera", "romã", "uva"]);
}

/// A pontuação só sai das pontas da palavra
#[test]
fn case_5() {
    let r = analyze("(bem-vindo) bem-vindo!", 5);
    assert_eq!(r.words, 2);
    assert_eq!(r.top_words, vec![("bem-vindo".into(), 2)]);
}

/// Algarismos fazem parte da palavra
#[test]
fn case_6() {
    let r = analyze("Rust 2024: (2024) rust 3D", 2);
    assert_eq!(r.words, 5);
    assert_eq!(r.top_words, vec![("2024".into(), 2), ("rust".into(), 2)]);
}
