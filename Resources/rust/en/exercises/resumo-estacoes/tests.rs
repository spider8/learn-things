use super::*;

/// Filters in order and picks the highest
#[test]
fn case_1() {
    assert_eq!(summary(&[("C", 5), ("A", 20), ("B", 100)], 0, 20), (vec!["C: 5".into(), "A: 20".into()], Some("A")));
}

/// Tie keeps the first station
#[test]
fn case_2() {
    assert_eq!(summary(&[("A", 8), ("B", 8)], 0, 10), (vec!["A: 8".into(), "B: 8".into()], Some("A")));
}

/// Works with negative totals
#[test]
fn case_3() {
    assert_eq!(summary(&[("A", -5), ("B", -2)], -10, -1), (vec!["A: -5".into(), "B: -2".into()], Some("B")));
}

/// None qualify
#[test]
fn case_4() {
    assert_eq!(summary(&[("A", 50)], 0, 10), (Vec::<String>::new(), None));
}

/// Both ends of the range are included
#[test]
fn case_5() {
    assert_eq!(summary(&[("A", 0), ("B", 10)], 0, 10), (vec!["A: 0".into(), "B: 10".into()], Some("B")));
}

/// A single station exactly at the minimum is the highest
#[test]
fn case_6() {
    assert_eq!(summary(&[("A", 0), ("B", 50)], 0, 10), (vec!["A: 0".into()], Some("A")));
}
