use super::*;

/// Accepts the correct implementation
#[test]
fn case_1() {
    check_clamp(|x, lo, hi| x.clamp(lo, hi));
}

/// Catches missing lower bound
#[test]
#[should_panic]
fn case_2() {
    // Wrong version: does not raise an x below the range up to min.
    check_clamp(|x, _lo, hi| x.min(hi));
}

/// Catches missing upper bound
#[test]
#[should_panic]
fn case_3() {
    // Wrong version: does not lower an x above the range down to max.
    check_clamp(|x, lo, _hi| x.max(lo));
}

/// Catches negative range bug
#[test]
#[should_panic]
fn case_4() {
    // Wrong version: replaces negative bounds with 0.
    check_clamp(|x, lo, hi| x.clamp(lo.max(0), hi.max(0)));
}

/// Catches min == max bug
#[test]
#[should_panic]
fn case_5() {
    // Wrong version: returns the bound plus 1 when min == max.
    check_clamp(|x, lo, hi| if lo == hi { lo.wrapping_add(1) } else { x.clamp(lo, hi) });
}
