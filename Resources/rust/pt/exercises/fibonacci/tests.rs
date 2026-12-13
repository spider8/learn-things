use super::*;

/// Os dois primeiros são 0 e 1
#[test]
fn comeco() {
    assert_eq!(fibonacci(0), 0);
    assert_eq!(fibonacci(1), 1);
}

/// Do 2 ao 6: 1, 2, 3, 5, 8
#[test]
fn primeiros() {
    let obtidos = [fibonacci(2), fibonacci(3), fibonacci(4), fibonacci(5), fibonacci(6)];
    assert_eq!(obtidos, [1, 2, 3, 5, 8]);
}

/// O décimo é 55
#[test]
fn decimo() {
    assert_eq!(fibonacci(10), 55);
}

/// O 50º sai na hora, sem recalcular os anteriores
#[test]
fn cinquenta() {
    assert_eq!(fibonacci(50), 12_586_269_025);
}

/// O 90º ainda cabe num u64
#[test]
fn noventa() {
    assert_eq!(fibonacci(90), 2_880_067_194_370_816_120);
}
