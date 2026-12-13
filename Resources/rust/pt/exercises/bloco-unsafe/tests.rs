use super::*;

/// Lê o valor apontado com segurança
#[test]
fn caso_1() {
    assert_eq!(ler_ponteiro(&42), 42);
    assert_eq!(ler_ponteiro(&-7), -7);
}
