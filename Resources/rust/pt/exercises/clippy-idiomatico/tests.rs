use super::*;

/// Encontra o primeiro texto útil já aparado
#[test]
fn case_1() {
    let v = vec!["".into(), "  \t ".into(), " Rust ".into(), "outro".into()];
    assert_eq!(first_non_empty(&v), Some("Rust"));
}

/// Lista vazia ou só espaços
#[test]
fn case_2() {
    assert_eq!(first_non_empty(&[]), None);
    let v = vec!["   ".into()];
    assert_eq!(first_non_empty(&v), None);
}
