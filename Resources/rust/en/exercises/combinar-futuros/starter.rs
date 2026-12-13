use std::future::Future;
use std::pin::Pin;
use std::task::{Context, Poll, Waker};

fn join_pair<A, B>(mut a: A, mut b: B) -> (A::Output, B::Output)
where
    A: Future + Unpin,
    B: Future + Unpin,
{
    let mut cx = Context::from_waker(Waker::noop());
    let ra = loop {
        if let Poll::Ready(v) = Pin::new(&mut a).poll(&mut cx) { break v; }
    };
    let rb = loop {
        if let Poll::Ready(v) = Pin::new(&mut b).poll(&mut cx) { break v; }
    };
    (ra, rb)
}

fn main() {
    println!("{:?}", join_pair(std::future::ready(1), std::future::ready(2)));
}
