use super::*;

/// Finds the first trimmed non-empty text
#[test]
fn case_1() {
    let v = vec!["".into(), "  \t ".into(), " Rust ".into(), "other".into()];
    assert_eq!(first_non_empty(&v), Some("Rust"));
}

/// Empty list or whitespace only
#[test]
fn case_2() {
    assert_eq!(first_non_empty(&[]), None);
    let v = vec!["   ".into()];
    assert_eq!(first_non_empty(&v), None);
}
