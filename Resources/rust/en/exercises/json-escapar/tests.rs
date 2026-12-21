use super::*;

/// Escapes quotes, backslash, newline, carriage return and tab
#[test]
fn case_1() {
    assert_eq!(escape_string("a\"b\\c\nd\te\rf"), "\"a\\\"b\\\\c\\nd\\te\\rf\"");
}

/// Serializes full struct to JSON
#[test]
fn case_2() {
    let r = Record { name: "Ana \"Dev\"".into(), active: false, score: -5 };
    assert_eq!(to_json(&r), "{\"name\":\"Ana \\\"Dev\\\"\",\"active\":false,\"score\":-5}");
}

/// Other control characters become \u00XX, and accents pass through as they are
#[test]
fn case_3() {
    assert_eq!(escape_string("\u{0}x\u{1f}"), "\"\\u0000x\\u001f\"");
    assert_eq!(escape_string("café"), "\"café\"");
    assert_eq!(escape_string("\u{8}\u{c}\u{7f}"), "\"\\u0008\\u000c\u{7f}\"");
}

/// No character below U+0020 comes out raw
#[test]
fn case_4() {
    for n in 0u8..0x20 {
        let out = escape_string(&char::from(n).to_string());
        assert!(!out.chars().any(|c| c < ' '), "U+{n:04X} came out raw in {out:?}");
    }
}
