use super::*;

/// Encontra o primeiro texto útil já aparado
#[test]
fn caso_1() {
    let v = vec!["".into(), "  \t ".into(), " Rust ".into(), "outro".into()];
    assert_eq!(primeiro_nao_vazio(&v), Some("Rust"));
}

/// Lista vazia ou só espaços
#[test]
fn caso_2() {
    assert_eq!(primeiro_nao_vazio(&[]), None);
    let v = vec!["   ".into()];
    assert_eq!(primeiro_nao_vazio(&v), None);
}
