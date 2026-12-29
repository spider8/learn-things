use super::*;

/// Every line comes out, in order
#[test]
fn lines_in_order() {
    let bytes = report(&["a=1", "b=2", "c=3"]).unwrap();
    assert_eq!(String::from_utf8(bytes).unwrap(), "a=1\nb=2\nc=3\n");
}

/// With no lines, nothing is written
#[test]
fn no_lines() {
    assert!(report(&[]).unwrap().is_empty());
}

/// More data than the buffer can hold
#[test]
fn larger_than_the_buffer() {
    let line = "x".repeat(100);
    let bytes = report(&vec![line.as_str(); 500]).unwrap();
    assert_eq!(bytes.len(), 500 * 101);
}
