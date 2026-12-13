use super::*;

/// Reads a number with spaces around it
#[test]
fn reads_with_spaces() {
    assert_eq!(read_number("  42 "), 42);
}

/// Reads a number without spaces
#[test]
fn reads_without_spaces() {
    assert_eq!(read_number("7"), 7);
}

/// Reads a negative number
#[test]
fn reads_negative() {
    assert_eq!(read_number(" -15"), -15);
}
