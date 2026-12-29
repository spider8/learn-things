use super::*;

/// As linhas saem todas, na ordem
#[test]
fn linhas_em_ordem() {
    let bytes = relatorio(&["a=1", "b=2", "c=3"]).unwrap();
    assert_eq!(String::from_utf8(bytes).unwrap(), "a=1\nb=2\nc=3\n");
}

/// Sem linhas, nada é gravado
#[test]
fn sem_linhas() {
    assert!(relatorio(&[]).unwrap().is_empty());
}

/// Mais dados do que cabe no buffer
#[test]
fn maior_que_o_buffer() {
    let linha = "x".repeat(100);
    let bytes = relatorio(&vec![linha.as_str(); 500]).unwrap();
    assert_eq!(bytes.len(), 500 * 101);
}
