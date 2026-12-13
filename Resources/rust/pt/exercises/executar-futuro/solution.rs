use std::future::Future;
use std::pin::{Pin, pin};
use std::task::{Context, Poll, Waker};

struct Espera {
    restantes: usize,
    valor: i32,
}

impl Future for Espera {
    type Output = i32;

    fn poll(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<Self::Output> {
        if self.restantes == 0 {
            Poll::Ready(self.valor)
        } else {
            self.restantes -= 1;
            cx.waker().wake_by_ref();
            Poll::Pending
        }
    }
}

fn rodar_contando<F: Future>(fut: F) -> (F::Output, usize) {
    let mut fut = pin!(fut);
    let mut cx = Context::from_waker(Waker::noop());
    let mut polls = 0usize;
    loop {
        polls += 1;
        if let Poll::Ready(v) = fut.as_mut().poll(&mut cx) {
            return (v, polls);
        }
    }
}

fn main() {
    println!("{:?}", rodar_contando(Espera { restantes: 2, valor: 42 }));
}
