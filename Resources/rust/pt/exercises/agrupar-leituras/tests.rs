use super::*;

/// Agrupa repetições e ordena pelo nome
#[test]
fn caso_1() {
    assert_eq!(agrupar(&[("Sol", 12), ("Lua", -3), ("Sol", 8)]), vec![("Lua".into(), -3), ("Sol".into(), 20)]);
}

/// Entrada vazia
#[test]
fn caso_2() {
    assert!(agrupar(&[]).is_empty());
}

/// Soma além de i32::MAX sem estouro
#[test]
fn caso_3() {
    assert_eq!(agrupar(&[("Sol", i32::MAX), ("Sol", 1)]), vec![("Sol".into(), i64::from(i32::MAX) + 1)]);
}
