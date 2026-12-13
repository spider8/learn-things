use super::*;

/// An ordinary age
#[test]
fn age() {
    assert!(matches!(parse_age(" 31 "), Ok(31)));
}

/// Text that is not a number becomes NotANumber, with the original error inside
#[test]
fn not_a_number() {
    match parse_age("thirty") {
        Err(AgeError::NotANumber(e)) => assert_eq!(e.to_string(), "invalid digit found in string"),
        other => panic!("expected NotANumber, got {other:?}"),
    }
}

/// Outside 0 to 150 is Impossible
#[test]
fn impossible() {
    assert!(matches!(parse_age("200"), Err(AgeError::Impossible(200))));
    assert!(matches!(parse_age("-1"), Err(AgeError::Impossible(-1))));
}

/// The conversion also works outside parse_age
#[test]
fn from() {
    let error = "x".parse::<i32>().unwrap_err();
    assert!(matches!(AgeError::from(error), AgeError::NotANumber(_)));
}
