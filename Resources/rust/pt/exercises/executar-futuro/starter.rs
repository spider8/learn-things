use std::future::Future;
use std::pin::{Pin, pin};
use std::task::{Context, Poll, Waker};

struct Espera {
    restantes: usize,
    valor: i32,
}

impl Future for Espera {
    type Output = i32;

    fn poll(self: Pin<&mut Self>, _cx: &mut Context<'_>) -> Poll<Self::Output> {
        Poll::Ready(self.valor)
    }
}

fn rodar_contando<F: Future>(fut: F) -> (F::Output, usize) {
    let mut fut = pin!(fut);
    let mut cx = Context::from_waker(Waker::noop());
    loop {
        if let Poll::Ready(v) = fut.as_mut().poll(&mut cx) {
            return (v, 0);
        }
    }
}

fn main() {
    println!("{:?}", rodar_contando(Espera { restantes: 2, valor: 42 }));
}
