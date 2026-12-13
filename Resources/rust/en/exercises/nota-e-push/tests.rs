use super::*;

/// The highest grade is the one from before the extra grade
#[test]
fn highest_before() {
    let mut grades = vec![7, 9, 4];
    assert_eq!(report(&mut grades, 10), "highest before: 9; now: [7, 9, 4, 10]");
}

/// The extra grade stays in the caller's list
#[test]
fn list_changed() {
    let mut grades = vec![5];
    report(&mut grades, 3);
    assert_eq!(grades, vec![5, 3]);
}
