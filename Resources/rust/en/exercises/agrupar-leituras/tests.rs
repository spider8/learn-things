use super::*;

/// Groups duplicates and sorts by name
#[test]
fn case_1() {
    assert_eq!(group(&[("Sol", 12), ("Lua", -3), ("Sol", 8)]), vec![("Lua".into(), -3), ("Sol".into(), 20)]);
}

/// Empty input
#[test]
fn case_2() {
    assert!(group(&[]).is_empty());
}

/// Sums past i32::MAX without overflow
#[test]
fn case_3() {
    assert_eq!(group(&[("Sol", i32::MAX), ("Sol", 1)]), vec![("Sol".into(), i64::from(i32::MAX) + 1)]);
}
