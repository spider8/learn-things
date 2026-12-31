use super::*;

/// Lê o valor apontado com segurança
#[test]
fn case_1() {
    assert_eq!(read_ref(&42), 42);
    assert_eq!(read_ref(&-7), -7);
}
