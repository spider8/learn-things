use std::future::Future;
use std::pin::Pin;
use std::task::{Context, Poll, Waker};

fn join_pair<A, B>(mut a: A, mut b: B) -> (A::Output, B::Output)
where
    A: Future + Unpin,
    B: Future + Unpin,
{
    let mut cx = Context::from_waker(Waker::noop());
    let mut res_a = None;
    let mut res_b = None;
    loop {
        if res_a.is_none() {
            if let Poll::Ready(v) = Pin::new(&mut a).poll(&mut cx) {
                res_a = Some(v);
            }
        }
        if res_b.is_none() {
            if let Poll::Ready(v) = Pin::new(&mut b).poll(&mut cx) {
                res_b = Some(v);
            }
        }
        if res_a.is_some() && res_b.is_some() {
            return (res_a.unwrap(), res_b.unwrap());
        }
    }
}

fn main() {
    println!(
        "{:?}",
        join_pair(std::future::ready(1), std::future::ready(2))
    );
}
