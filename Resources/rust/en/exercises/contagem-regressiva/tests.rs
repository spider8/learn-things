use super::*;

/// From 5 down to 1, one at a time
#[test]
fn one_at_a_time() {
    assert_eq!(Countdown::new(5, 1).collect::<Vec<_>>(), vec![5, 4, 3, 2, 1]);
}

/// With a bigger step, it stops before going past zero
#[test]
fn bigger_step() {
    assert_eq!(Countdown::new(10, 3).collect::<Vec<_>>(), vec![10, 7, 4, 1]);
    assert_eq!(Countdown::new(6, 2).collect::<Vec<_>>(), vec![6, 4, 2]);
}

/// Starting from zero, there is nothing
#[test]
fn from_zero() {
    assert_eq!(Countdown::new(0, 1).next(), None);
}

/// Once it is done, it stays done
#[test]
fn stays_done() {
    let mut c = Countdown::new(1, 1);
    assert_eq!(c.next(), Some(1));
    assert_eq!(c.next(), None);
    assert_eq!(c.next(), None);
}

/// The adapters work for free
#[test]
fn adapters() {
    let sum: u32 = Countdown::new(4, 1).filter(|n| n % 2 == 0).sum();
    assert_eq!(sum, 6);
}
