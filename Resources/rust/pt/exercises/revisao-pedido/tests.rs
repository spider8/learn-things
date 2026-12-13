use super::*;

/// Preserva o nome
#[test]
fn caso_1() {
    assert_eq!(pedido(" kiwi : 3 "), Ok(("kiwi", 3)));
}

/// Erro no formato
#[test]
fn caso_2() {
    for s in ["kiwi", "  :x"] {
        assert_eq!(pedido(s), Err("formato"));
    }
}

/// Recusa zero, texto e excesso
#[test]
fn caso_3() {
    for s in ["a:0", "a:b", "a:65536"] {
        assert_eq!(pedido(s), Err("quantidade"));
    }
}
