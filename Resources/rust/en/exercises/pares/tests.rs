use super::*;

/// Starts at 0 and walks two by two
#[test]
fn first() {
    let first: Vec<u32> = evens().take(4).collect();
    assert_eq!(first, vec![0, 2, 4, 6]);
}

/// It does not end: the thousandth after zero is 2000
#[test]
fn endless() {
    assert_eq!(evens().nth(1000), Some(2000));
}
