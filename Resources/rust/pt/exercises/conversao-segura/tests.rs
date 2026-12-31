use super::*;

/// Distâncias diferentes
#[test]
fn case_1() {
    assert_eq!(distance(3, 8), 11);
}

/// Dois máximos
#[test]
fn case_2() {
    assert_eq!(distance(u16::MAX, u16::MAX), 131070);
}
