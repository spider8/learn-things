use super::*;

/// Adds one number per line
#[test]
fn adds() {
    assert_eq!(sum_lines("10\n20\n-5"), Ok(25));
}

/// Empty lines and spaces are skipped
#[test]
fn skips_empty() {
    assert_eq!(sum_lines("\n  7 \n\n\n3\n"), Ok(10));
}

/// A text with no numbers adds up to zero
#[test]
fn empty() {
    assert_eq!(sum_lines(""), Ok(0));
}

/// A line that is not a number becomes the parse error
#[test]
fn error() {
    let error = sum_lines("10\ntwenty\n30").unwrap_err();
    assert_eq!(error.to_string(), "invalid digit found in string");
}

/// Numbers beyond i32 count too
#[test]
fn large() {
    assert_eq!(sum_lines("3000000000\n3000000000"), Ok(6_000_000_000));
}

/// A line with only spaces, between two numbers, is skipped
#[test]
fn only_spaces() {
    assert_eq!(sum_lines("3\n   \n\t\n4"), Ok(7));
}
