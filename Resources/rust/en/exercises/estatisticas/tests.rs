use super::*;

/// A grade of 6 or more passes
#[test]
fn passed() {
    assert_eq!(passed_count(&[8.0, 5.5, 7.0, 9.5, 4.0]), 3);
    assert_eq!(passed_count(&[6.0, 5.9]), 1);
}

/// The average of the passing grades only
#[test]
fn average() {
    assert_eq!(passing_average(&[8.0, 5.5, 7.0, 9.0, 4.0]), Some(8.0));
}

/// No passing grades, no average
#[test]
fn average_without_passing() {
    assert_eq!(passing_average(&[3.0, 5.0]), None);
    assert_eq!(passing_average(&[]), None);
}

/// The names that start with the letter, in uppercase and in their original order
#[test]
fn names() {
    assert_eq!(names_starting_with(&["ana", "Ben", "alice", "carl"], 'a'), vec!["ANA", "ALICE"]);
}

/// The initial ignores case
#[test]
fn names_uppercase() {
    assert_eq!(names_starting_with(&["Bea", "ben", "Carl"], 'B'), vec!["BEA", "BEN"]);
}

/// Accented initials ignore case and keep the accent
#[test]
fn accented_initial() {
    for letter in ['Á', 'á'] {
        assert_eq!(names_starting_with(&["Álvaro", "", "Ana", "ágata"], letter), vec!["ÁLVARO", "ÁGATA"]);
    }
}

/// A grade of exactly 6.0 counts in the average
#[test]
fn average_at_the_limit() {
    assert_eq!(passing_average(&[6.0, 9.0, 5.9]), Some(7.5));
}
