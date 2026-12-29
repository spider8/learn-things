use super::*;

/// Começa em 0 e anda de dois em dois
#[test]
fn primeiros() {
    let primeiros: Vec<u32> = pares().take(4).collect();
    assert_eq!(primeiros, vec![0, 2, 4, 6]);
}

/// Não acaba: o milésimo depois do zero é o 2000
#[test]
fn sem_fim() {
    assert_eq!(pares().nth(1000), Some(2000));
}
