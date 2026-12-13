use super::*;

/// The sum done on the other thread
#[test]
fn sum() {
    assert_eq!(sum_in_another_thread(vec![1, 2, 3]), 6);
    assert_eq!(sum_in_another_thread(Vec::new()), 0);
}
