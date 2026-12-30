use super::*;

/// Builds Ana's profile
#[test]
fn anas_profile() {
    assert_eq!(profile("Ana", 31, 1.68), "Ana, 31 years old, 1.68 m");
}

/// The height always has two decimal places
#[test]
fn height_with_two_decimals() {
    assert_eq!(profile("Kai", 9, 1.3), "Kai, 9 years old, 1.30 m");
    assert_eq!(profile("Leo", 40, 1.756), "Leo, 40 years old, 1.76 m");
}

/// Right-aligns a short text in 8 columns
#[test]
fn column_aligns_right() {
    assert_eq!(column("Rust"), "[    Rust]");
}

/// An 8-character text fills the whole column
#[test]
fn full_column() {
    assert_eq!(column("compiler"), "[compiler]");
}

/// An accented letter takes one column
#[test]
fn column_with_accents() {
    assert_eq!(column("café"), "[    café]");
}
