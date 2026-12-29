use super::*;

/// Accepts the correct implementation
#[test]
fn case_1() {
    check_discount(|price| if price >= 100 { price - price / 10 } else { price });
}

/// Detects a missing discount
#[test]
#[should_panic]
fn case_2() {
    check_discount(|price| price);
}

/// Detects a discount on every purchase
#[test]
#[should_panic]
fn case_3() {
    check_discount(|price| price - price / 10);
}

/// Detects one that starts after 100
#[test]
#[should_panic]
fn case_4() {
    check_discount(|price| if price > 100 { price - price / 10 } else { price });
}

/// Detects one that starts too early
#[test]
#[should_panic]
fn case_5() {
    check_discount(|price| if price >= 50 { price - price / 10 } else { price });
}

/// Detects a 20% discount
#[test]
#[should_panic]
fn case_6() {
    check_discount(|price| if price >= 100 { price - price / 5 } else { price });
}
