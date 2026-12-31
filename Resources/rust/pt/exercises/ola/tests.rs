use super::*;

/// Cumprimenta a Ana
#[test]
fn greets_ana() {
    assert_eq!(greeting("Ana"), "Olá, Ana!");
}

/// Cumprimenta um nome composto
#[test]
fn greets_two_part_name() {
    assert_eq!(greeting("Maria Clara"), "Olá, Maria Clara!");
}
