use super::*;

/// Devolve o valor anterior
#[test]
fn case_1() {
    assert_eq!(close(&Cell::new(42)), 42);
}

/// Leitores observam a mudança
#[test]
fn case_2() {
    let n = Cell::new(u32::MAX);
    let a = &n;
    assert_eq!(close(&n), u32::MAX);
    assert_eq!(a.get(), 0);
    assert_eq!(close(a), 0);
}
