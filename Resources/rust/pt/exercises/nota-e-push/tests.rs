use super::*;

/// A maior nota é a de antes do acréscimo
#[test]
fn highest_before() {
    let mut grades = vec![7, 9, 4];
    assert_eq!(report(&mut grades, 10), "maior antes: 9; agora: [7, 9, 4, 10]");
}

/// A nota extra fica na lista de quem chamou
#[test]
fn list_changed() {
    let mut grades = vec![5];
    report(&mut grades, 3);
    assert_eq!(grades, vec![5, 3]);
}
