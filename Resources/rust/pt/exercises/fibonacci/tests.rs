use super::*;

/// Os dois primeiros são 0 e 1
#[test]
fn start() {
    assert_eq!(fibonacci(0), 0);
    assert_eq!(fibonacci(1), 1);
}

/// Do 2 ao 6: 1, 2, 3, 5, 8
#[test]
fn first_few() {
    let got = [fibonacci(2), fibonacci(3), fibonacci(4), fibonacci(5), fibonacci(6)];
    assert_eq!(got, [1, 2, 3, 5, 8]);
}

/// O décimo é 55
#[test]
fn tenth() {
    assert_eq!(fibonacci(10), 55);
}

/// O 50º sai na hora, sem recalcular os anteriores
#[test]
fn fiftieth() {
    assert_eq!(fibonacci(50), 12_586_269_025);
}

/// O 90º ainda cabe num u64
#[test]
fn ninetieth() {
    assert_eq!(fibonacci(90), 2_880_067_194_370_816_120);
}

/// O 92º e o 93º, o último que cabe num u64
#[test]
fn last_ones() {
    assert_eq!(fibonacci(92), 7_540_113_804_746_346_429);
    assert_eq!(fibonacci(93), 12_200_160_415_121_876_738);
}
