use super::*;

/// Swaps valid elements including non-Copy types
#[test]
fn case_1() {
    let mut v = vec![String::from("a"), String::from("b"), String::from("c")];
    assert!(safe_swap(&mut v, 0, 2));
    assert_eq!(v, ["c", "b", "a"]);
}

/// Same in-bounds index returns true unchanged
#[test]
fn case_2() {
    let mut v = [1, 2, 3];
    assert!(safe_swap(&mut v, 1, 1));
    assert_eq!(v, [1, 2, 3]);
}

/// Out-of-bounds index returns false without panicking
#[test]
fn case_3() {
    let mut v = [1, 2];
    assert!(!safe_swap(&mut v, 0, 2));
    assert!(!safe_swap(&mut v, 5, 1));
    assert!(!safe_swap(&mut v, 5, 5));
    assert_eq!(v, [1, 2]);
}

/// The last valid index is the length minus one, for `i` as well as for `j`
#[test]
fn case_4() {
    let mut v = [1, 2, 3];
    assert!(safe_swap(&mut v, 2, 0));
    assert_eq!(v, [3, 2, 1]);
    assert!(!safe_swap(&mut v, 3, 0));
    assert_eq!(v, [3, 2, 1]);
}
