use super::*;
use std::pin::pin;
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::task::{Context, Poll, Wake, Waker};

/// Devolve Pending N vezes antes de Ready
#[test]
fn case_1() {
    assert_eq!(run_counting(Delay { remaining: 3, value: 99 }), (99, 4));
    assert_eq!(run_counting(Delay { remaining: 0, value: 7 }), (7, 1));
}

/// Funciona com qualquer async fn
#[test]
fn case_2() {
    async fn calc() -> i32 {
        let a = Delay { remaining: 2, value: 20 }.await;
        let b = Delay { remaining: 1, value: 22 }.await;
        a + b
    }
    assert_eq!(run_counting(calc()), (42, 4));
}

struct Counter(AtomicUsize);

impl Wake for Counter {
    fn wake(self: Arc<Self>) {
        self.wake_by_ref();
    }

    fn wake_by_ref(self: &Arc<Self>) {
        self.0.fetch_add(1, Ordering::SeqCst);
    }
}

/// Acorda o waker uma vez a cada Pending
#[test]
fn case_3() {
    let counter = Arc::new(Counter(AtomicUsize::new(0)));
    let waker = Waker::from(counter.clone());
    let mut cx = Context::from_waker(&waker);
    let mut delay = pin!(Delay { remaining: 2, value: 5 });
    assert_eq!(delay.as_mut().poll(&mut cx), Poll::Pending);
    assert_eq!(counter.0.load(Ordering::SeqCst), 1);
    assert_eq!(delay.as_mut().poll(&mut cx), Poll::Pending);
    assert_eq!(counter.0.load(Ordering::SeqCst), 2);
    assert_eq!(delay.as_mut().poll(&mut cx), Poll::Ready(5));
}
