use super::*;

/// Lê um número com espaços em volta
#[test]
fn reads_with_spaces() {
    assert_eq!(read_number("  42 "), 42);
}

/// Lê um número sem espaços
#[test]
fn reads_without_spaces() {
    assert_eq!(read_number("7"), 7);
}

/// Lê um número negativo
#[test]
fn reads_negative() {
    assert_eq!(read_number(" -15"), -15);
}
