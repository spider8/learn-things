use super::*;

/// Joins labels via dynamic dispatch
#[test]
fn case_1() {
    let a = Tag("A".into());
    let b = a.clone_it();
    assert_eq!(join_labels(&[&a, &b]), "A, A");
}
