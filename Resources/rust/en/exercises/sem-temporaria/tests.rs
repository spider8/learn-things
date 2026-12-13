use super::*;

/// Ordinary area
#[test]
fn case_1() {
    assert_eq!(area(4, 7), 28);
}

/// One zero side
#[test]
fn case_2() {
    assert_eq!(area(0, 9), 0);
}

/// Product exceeds u32
#[test]
fn case_3() {
    assert_eq!(area(100_000, 100_000), 10_000_000_000);
}
