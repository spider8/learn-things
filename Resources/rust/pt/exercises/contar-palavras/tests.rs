use super::*;

/// Conta cada palavra
#[test]
fn counts_each() {
    let c = count_words("o rato roeu o rato");
    assert_eq!(c.get("rato"), Some(&2));
    assert_eq!(c.get("roeu"), Some(&1));
    assert_eq!(c.len(), 3);
}

/// Maiúsculas e minúsculas contam como a mesma palavra
#[test]
fn ignores_case() {
    let c = count_words("O rato e o Rato");
    assert_eq!(c.get("o"), Some(&2));
    assert_eq!(c.get("rato"), Some(&2));
    assert_eq!(c.get("O"), None);
}

/// Texto vazio não tem palavras
#[test]
fn empty() {
    assert!(count_words("   ").is_empty());
}

/// vezes dá zero para o que não apareceu
#[test]
fn times_missing() {
    let c = count_words("um dois");
    assert_eq!(times(&c, "três"), 0);
}

/// vezes também ignora maiúsculas
#[test]
fn times_uppercase() {
    let c = count_words("Roma roma ROMA");
    assert_eq!(times(&c, "Roma"), 3);
}

/// Uma maiúscula com acento conta como a mesma letra
#[test]
fn accented_capitals() {
    let c = count_words("Água água");
    assert_eq!(c.get("água"), Some(&2));
    assert_eq!(times(&c, "ÁGUA"), 2);
}
