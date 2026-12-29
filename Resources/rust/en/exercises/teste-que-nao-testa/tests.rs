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
    // Wrong version: always charges the full price.
    check_discount(|price| price);
}

/// Detects a discount on every purchase
#[test]
#[should_panic]
fn case_3() {
    // Wrong version: gives the discount on every purchase, even small ones.
    check_discount(|price| price - price / 10);
}

/// Detects one that starts after 100
#[test]
#[should_panic]
fn case_4() {
    // Wrong version: only gives the discount above 100, not from 100 on.
    check_discount(|price| if price > 100 { price - price / 10 } else { price });
}

/// Detects one that starts too early
#[test]
#[should_panic]
fn case_5() {
    // Wrong version: gives the discount from 50 on.
    check_discount(|price| if price >= 50 { price - price / 10 } else { price });
}

/// Detects a 20% discount
#[test]
#[should_panic]
fn case_6() {
    // Wrong version: gives a 20% discount, not 10%.
    check_discount(|price| if price >= 100 { price - price / 5 } else { price });
}
