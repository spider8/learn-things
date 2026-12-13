use super::*;

/// Lê um número com espaços em volta
#[test]
fn le_com_espacos() {
    assert_eq!(ler_numero("  42 "), 42);
}

/// Lê um número sem espaços
#[test]
fn le_sem_espacos() {
    assert_eq!(ler_numero("7"), 7);
}

/// Lê um número negativo
#[test]
fn le_negativo() {
    assert_eq!(ler_numero(" -15"), -15);
}
