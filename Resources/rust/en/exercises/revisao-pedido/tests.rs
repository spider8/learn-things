use super::*;

/// Keeps the name
#[test]
fn case_1() {
    assert_eq!(order(" kiwi : 3 "), Ok(("kiwi", 3)));
}

/// Bad format
#[test]
fn case_2() {
    for s in ["kiwi", "  :x"] {
        assert_eq!(order(s), Err("format"));
    }
}

/// Rejects zero, text and overflow
#[test]
fn case_3() {
    for s in ["a:0", "a:b", "a:65536"] {
        assert_eq!(order(s), Err("quantity"));
    }
}
