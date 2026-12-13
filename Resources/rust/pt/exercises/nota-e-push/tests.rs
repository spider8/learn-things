use super::*;

/// A maior nota é a de antes do acréscimo
#[test]
fn maior_antes() {
    let mut notas = vec![7, 9, 4];
    assert_eq!(relatorio(&mut notas, 10), "maior antes: 9; agora: [7, 9, 4, 10]");
}

/// A nota extra fica na lista de quem chamou
#[test]
fn lista_alterada() {
    let mut notas = vec![5];
    relatorio(&mut notas, 3);
    assert_eq!(notas, vec![5, 3]);
}
