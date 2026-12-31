use super::*;

/// de monta a lista na mesma ordem
#[test]
fn builds() {
    assert_eq!(
        from_slice(&[1, 2]),
        Item(1, Box::new(Item(2, Box::new(End))))
    );
}

/// Uma lista vazia é só o End
#[test]
fn empty() {
    assert_eq!(from_slice(&[]), End);
    assert_eq!(length(&End), 0);
    assert_eq!(sum(&End), 0);
}

/// Tamanho e soma
#[test]
fn totals() {
    let list = from_slice(&[4, 8, 15, 16]);
    assert_eq!(length(&list), 4);
    assert_eq!(sum(&list), 43);
}

/// Também com negativos
#[test]
fn negatives() {
    assert_eq!(sum(&from_slice(&[-5, 2])), -3);
}
