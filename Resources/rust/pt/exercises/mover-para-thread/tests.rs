use super::*;

/// A soma feita na outra thread
#[test]
fn sum() {
    assert_eq!(sum_in_another_thread(vec![1, 2, 3]), 6);
    assert_eq!(sum_in_another_thread(Vec::new()), 0);
}
