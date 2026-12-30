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
    // Wrong version: returns the last item and leaves it in the vector.
    check_pop(|v| v.last().copied());
}

/// Catches clearing the entire vector
#[test]
#[should_panic]
fn case_3() {
    // Wrong version: returns the last item and empties the whole vector.
    check_pop(|v| { let x = v.pop(); v.clear(); x });
}

/// Catches removing the first item
#[test]
#[should_panic]
fn case_4() {
    // Wrong version: removes and returns the first item, not the last.
    check_pop(|v| if v.is_empty() { None } else { Some(v.remove(0)) });
}

/// Catches wrong result on empty vector
#[test]
#[should_panic]
fn case_5() {
    // Wrong version: returns Some(0) when the vector is empty, not None.
    check_pop(|v| v.pop().or(Some(0)));
}

/// Catches returning the wrong item
#[test]
#[should_panic]
fn case_6() {
    // Wrong version: removes the last item and returns the first.
    check_pop(|v| { let x = v.first().copied(); v.pop(); x });
}

/// Catches an empty vector that gains an item
#[test]
#[should_panic]
fn case_7() {
    // Wrong version: returns None for an empty vector, but leaves a 0 in it.
    check_pop(|v| { let x = v.pop(); if x.is_none() { v.push(0); } x });
}
