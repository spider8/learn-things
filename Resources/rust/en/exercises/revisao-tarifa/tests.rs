use super::*;

/// No trip
#[test]
fn case_1() {
    assert_eq!(fare(0), (0, 0));
}

/// Minimum fare
#[test]
fn case_2() {
    assert_eq!(fare(1), (300, 0));
    assert_eq!(fare(5), (300, 0));
}

/// Charge only extra distance
#[test]
fn case_3() {
    assert_eq!(fare(8), (540, 3));
}

/// A long ride
#[test]
fn case_4() {
    assert_eq!(fare(1000), (79_900, 995));
}
