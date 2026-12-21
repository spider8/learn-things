use super::*;

/// Accepts the correct implementation
#[test]
fn case_1() {
    check_pop(|v| v.pop());
}

/// Catches reading without removing
#[test]
#[should_panic]
fn case_2() {
    check_pop(|v| v.last().copied());
}

/// Catches clearing the entire vector
#[test]
#[should_panic]
fn case_3() {
    check_pop(|v| { let x = v.pop(); v.clear(); x });
}

/// Catches removing the first item
#[test]
#[should_panic]
fn case_4() {
    check_pop(|v| if v.is_empty() { None } else { Some(v.remove(0)) });
}

/// Catches wrong result on empty vector
#[test]
#[should_panic]
fn case_5() {
    check_pop(|v| v.pop().or(Some(0)));
}

/// Catches returning the wrong item
#[test]
#[should_panic]
fn case_6() {
    check_pop(|v| { let x = v.first().copied(); v.pop(); x });
}
