use super::*;

/// The part before the separator
#[test]
fn cuts() {
    assert_eq!(before("name=Ana", "="), "name");
    assert_eq!(before("a, b, c", ", "), "a");
}

/// Without a separator, the whole text
#[test]
fn no_separator() {
    assert_eq!(before("alone", ";"), "alone");
}

/// The separator can die before the result
#[test]
fn temporary_separator() {
    let line = String::from("port:8080");
    let key: &str;
    {
        let sep = String::from(":");
        key = before(&line, &sep);
    }
    assert_eq!(key, "port");
}
