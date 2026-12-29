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
    // Wrong version: accepts one more message when the mailbox is exactly full.
    check_capacity(|used, cap| used <= cap);
}

/// Catches always returning true
#[test]
#[should_panic]
fn case_3() {
    // Wrong version: always accepts, even when the mailbox is full.
    check_capacity(|_, _| true);
}

/// Catches always returning false
#[test]
#[should_panic]
fn case_4() {
    // Wrong version: always refuses, even with room to spare.
    check_capacity(|_, _| false);
}

/// Catches accepting zero capacity
#[test]
#[should_panic]
fn case_5() {
    // Wrong version: accepts any message in a mailbox of capacity zero.
    check_capacity(|used, cap| cap == 0 || used < cap);
}
