use super::*;

/// Junta rótulos por despacho dinâmico
#[test]
fn caso_1() {
    let a = Etiqueta("A".into());
    let b = a.clonar();
    assert_eq!(juntar(&[&a, &b]), "A, A");
}
