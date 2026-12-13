use super::*;

/// Accepts the correct implementation
#[test]
fn case_1() {
    check_capacity(|used, cap| used < cap);
}

/// Catches <= at the boundary
#[test]
#[should_panic]
fn case_2() {
    check_capacity(|used, cap| used <= cap);
}

/// Catches always returning true
#[test]
#[should_panic]
fn case_3() {
    check_capacity(|_, _| true);
}

/// Catches always returning false
#[test]
#[should_panic]
fn case_4() {
    check_capacity(|_, _| false);
}

/// Catches accepting zero capacity
#[test]
#[should_panic]
fn case_5() {
    check_capacity(|used, cap| cap == 0 || used < cap);
}
