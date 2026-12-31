use super::*;

/// Começa em 0 e anda de dois em dois
#[test]
fn first() {
    let first: Vec<u32> = evens().take(4).collect();
    assert_eq!(first, vec![0, 2, 4, 6]);
}

/// Não acaba: o milésimo depois do zero é o 2000
#[test]
fn endless() {
    assert_eq!(evens().nth(1000), Some(2000));
}
