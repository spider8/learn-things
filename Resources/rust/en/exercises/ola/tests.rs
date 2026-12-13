use super::*;

/// Greets Ana
#[test]
fn greets_ana() {
    assert_eq!(greeting("Ana"), "Hello, Ana!");
}

/// Greets a two-part name
#[test]
fn greets_two_part_name() {
    assert_eq!(greeting("Mary Jane"), "Hello, Mary Jane!");
}
