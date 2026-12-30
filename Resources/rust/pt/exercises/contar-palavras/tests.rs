use super::*;

/// Conta cada palavra
#[test]
fn conta() {
    let c = contar("o rato roeu o rato");
    assert_eq!(c.get("rato"), Some(&2));
    assert_eq!(c.get("roeu"), Some(&1));
    assert_eq!(c.len(), 3);
}

/// Maiúsculas e minúsculas contam como a mesma palavra
#[test]
fn sem_maiusculas() {
    let c = contar("O rato e o Rato");
    assert_eq!(c.get("o"), Some(&2));
    assert_eq!(c.get("rato"), Some(&2));
    assert_eq!(c.get("O"), None);
}

/// Texto vazio não tem palavras
#[test]
fn vazio() {
    assert!(contar("   ").is_empty());
}

/// vezes dá zero para o que não apareceu
#[test]
fn vezes_ausente() {
    let c = contar("um dois");
    assert_eq!(vezes(&c, "três"), 0);
}

/// vezes também ignora maiúsculas
#[test]
fn vezes_maiuscula() {
    let c = contar("Roma roma ROMA");
    assert_eq!(vezes(&c, "Roma"), 3);
}

/// Uma maiúscula com acento conta como a mesma letra
#[test]
fn maiusculas_acentuadas() {
    let c = contar("Água água");
    assert_eq!(c.get("água"), Some(&2));
    assert_eq!(vezes(&c, "ÁGUA"), 2);
}
