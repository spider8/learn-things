use super::*;

/// Adds the cents from both sides
#[test]
fn adds() {
    assert_eq!(Money { cents: 650 } + Money { cents: 420 }, Money { cents: 1070 });
}

/// Multiplies by the quantity
#[test]
fn multiplies() {
    assert_eq!(Money { cents: 650 } * 3, Money { cents: 1950 });
    assert_eq!(Money { cents: 650 } * 0, Money { cents: 0 });
}

/// A refund is a negative amount
#[test]
fn refund() {
    let bill = Money { cents: 500 } + Money { cents: 200 } * -1;
    assert_eq!(bill, Money { cents: 300 });
}
