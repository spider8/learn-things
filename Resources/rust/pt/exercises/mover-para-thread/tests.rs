use super::*;

/// A soma feita na outra thread
#[test]
fn soma() {
    assert_eq!(somar_em_outra_thread(vec![1, 2, 3]), 6);
    assert_eq!(somar_em_outra_thread(Vec::new()), 0);
}
