use super::*;
use std::task::Waker;

/// The sum comes out right, after one pause
#[test]
fn sums_after_a_pause() {
    let mut cx = Context::from_waker(Waker::noop());
    let mut task = schedule(record(5));
    assert_eq!(task.as_mut().poll(&mut cx), Poll::Pending);
    assert_eq!(task.as_mut().poll(&mut cx), Poll::Ready(5));
}

/// During the pause, the lock is free for another task
#[test]
fn lock_is_free_during_the_pause() {
    let mut cx = Context::from_waker(Waker::noop());
    let mut a = schedule(record(2));
    let mut b = schedule(record(10));
    assert_eq!(a.as_mut().poll(&mut cx), Poll::Pending);
    assert!(TOTAL.try_lock().is_ok());
    assert_eq!(b.as_mut().poll(&mut cx), Poll::Pending);
    assert_eq!(a.as_mut().poll(&mut cx), Poll::Ready(2));
    assert_eq!(b.as_mut().poll(&mut cx), Poll::Ready(12));
}
