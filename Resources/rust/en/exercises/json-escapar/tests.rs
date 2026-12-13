use super::*;

/// Escapes quotes, backslash, newline and tab
#[test]
fn case_1() {
    assert_eq!(escape_string("a\"b\\c\nd\te"), "\"a\\\"b\\\\c\\nd\\te\"");
}

/// Serializes full struct to JSON
#[test]
fn case_2() {
    let r = Record { name: "Ana \"Dev\"".into(), active: false, score: -5 };
    assert_eq!(to_json(&r), "{\"name\":\"Ana \\\"Dev\\\"\",\"active\":false,\"score\":-5}");
}
