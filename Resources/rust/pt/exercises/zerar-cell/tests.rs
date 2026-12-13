use super::*;

/// Devolve o valor anterior
#[test]
fn caso_1() {
    assert_eq!(fechar(&Cell::new(42)), 42);
}

/// Leitores observam a mudança
#[test]
fn caso_2() {
    let n = Cell::new(u32::MAX);
    let a = &n;
    assert_eq!(fechar(&n), u32::MAX);
    assert_eq!(a.get(), 0);
    assert_eq!(fechar(a), 0);
}
