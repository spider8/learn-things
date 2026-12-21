use super::*;

/// Groups, skips blanks and sorts
#[test]
fn case_1() {
    assert_eq!(report("Sol, 12\n   \nMoon,-3\nSol,8"), Ok(vec![("Moon".into(), -3), ("Sol".into(), 20)]));
}

/// Empty or blank text
#[test]
fn case_2() {
    assert_eq!(report(" \n\n\t "), Ok(vec![]));
}

/// Invalid line after blanks keeps real line number
#[test]
fn case_3() {
    assert_eq!(report("Sol,1\n\n  \nbad"), Err(4));
}

/// First invalid line wins
#[test]
fn case_4() {
    assert_eq!(report("Sol,1\n ,2\nMoon,x"), Err(2));
}

/// Sums without i32 overflow
#[test]
fn case_5() {
    assert_eq!(report("Sol,2147483647\nSol,1"), Ok(vec![("Sol".into(), 2_147_483_648)]));
}

/// Many stations come out in alphabetical order
#[test]
fn case_6() {
    let text = ["Earth", "Sol", "Mars", "Moon", "Venus", "Ceres", "Io", "Titan"].map(|n| format!("{n},1")).join("\n");
    let output: Vec<String> = report(&text).unwrap().into_iter().map(|(n, _)| n).collect();
    assert_eq!(output, ["Ceres", "Earth", "Io", "Mars", "Moon", "Sol", "Titan", "Venus"]);
}

/// A number that does not parse is an invalid line too
#[test]
fn case_7() {
    assert_eq!(report("Sol,1\nMars,x"), Err(2));
    assert_eq!(report("Mars,3000000000"), Err(1));
}
