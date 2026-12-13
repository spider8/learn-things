use super::*;

/// Distâncias diferentes
#[test]
fn caso_1() {
    assert_eq!(distancia(3, 8), 11);
}

/// Dois máximos
#[test]
fn caso_2() {
    assert_eq!(distancia(u16::MAX, u16::MAX), 131070);
}
