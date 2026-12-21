use super::*;

/// Groups duplicates and sorts by name
#[test]
fn case_1() {
    assert_eq!(group(&[("Sol", 12), ("Moon", -3), ("Sol", 8)]), vec![("Moon".into(), -3), ("Sol".into(), 20)]);
}

/// Empty input
#[test]
fn case_2() {
    assert!(group(&[]).is_empty());
}

/// Sums past i32::MAX without overflow
#[test]
fn case_3() {
    assert_eq!(group(&[("Sol", i32::MAX), ("Sol", 1)]), vec![("Sol".into(), i64::from(i32::MAX) + 1)]);
}

/// Many stations come out in alphabetical order, not in the order they arrived
#[test]
fn case_4() {
    let names = ["Earth", "Sol", "Mars", "Moon", "Venus", "Ceres", "Io", "Titan"];
    let readings: Vec<(&str, i32)> = names.iter().map(|n| (*n, 1)).collect();
    let output: Vec<String> = group(&readings).into_iter().map(|(n, _)| n).collect();
    assert_eq!(output, ["Ceres", "Earth", "Io", "Mars", "Moon", "Sol", "Titan", "Venus"]);
}
