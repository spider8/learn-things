use super::*;

/// Junta rótulos por despacho dinâmico
#[test]
fn case_1() {
    let a = Tag("A".into());
    let b = a.clone_it();
    assert_eq!(join_labels(&[&a, &b]), "A, A");
}
