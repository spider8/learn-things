use super::*;
use std::pin::pin;
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::task::{Context, Poll, Wake, Waker};

/// Devolve Pending N vezes antes de Ready
#[test]
fn caso_1() {
    assert_eq!(rodar_contando(Espera { restantes: 3, valor: 99 }), (99, 4));
    assert_eq!(rodar_contando(Espera { restantes: 0, valor: 7 }), (7, 1));
}

/// Funciona com qualquer async fn
#[test]
fn caso_2() {
    async fn calc() -> i32 {
        let a = Espera { restantes: 2, valor: 20 }.await;
        let b = Espera { restantes: 1, valor: 22 }.await;
        a + b
    }
    assert_eq!(rodar_contando(calc()), (42, 4));
}

struct Contador(AtomicUsize);

impl Wake for Contador {
    fn wake(self: Arc<Self>) {
        self.wake_by_ref();
    }

    fn wake_by_ref(self: &Arc<Self>) {
        self.0.fetch_add(1, Ordering::SeqCst);
    }
}

/// Acorda o waker uma vez a cada Pending
#[test]
fn caso_3() {
    let contador = Arc::new(Contador(AtomicUsize::new(0)));
    let waker = Waker::from(contador.clone());
    let mut cx = Context::from_waker(&waker);
    let mut espera = pin!(Espera { restantes: 2, valor: 5 });
    assert_eq!(espera.as_mut().poll(&mut cx), Poll::Pending);
    assert_eq!(contador.0.load(Ordering::SeqCst), 1);
    assert_eq!(espera.as_mut().poll(&mut cx), Poll::Pending);
    assert_eq!(contador.0.load(Ordering::SeqCst), 2);
    assert_eq!(espera.as_mut().poll(&mut cx), Poll::Ready(5));
}
