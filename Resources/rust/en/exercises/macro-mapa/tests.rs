#[allow(unused_imports)] // the macro gets here without the import; a function it calls does not
use super::*;

/// Builds empty and multi-entry maps
#[test]
fn case_1() {
    let empty: std::collections::HashMap<&str, i32> = map!();
    assert!(empty.is_empty());
    let grades: std::collections::HashMap<&str, i32> = map! { "Ana" => 9, "Bia" => 10 };
    assert_eq!(grades.len(), 2);
    assert_eq!(grades["Ana"], 9);
    assert_eq!(grades["Bia"], 10);
}

/// Allows trailing comma and expressions
#[test]
fn case_2() {
    let x = 4;
    let m: std::collections::HashMap<i32, i32> = map! {
        1 => x + 1,
        2 => x * 2,
    };
    assert_eq!(m[&1], 5);
    assert_eq!(m[&2], 8);
}
