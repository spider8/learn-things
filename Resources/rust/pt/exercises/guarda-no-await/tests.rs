use super::*;
use std::task::Waker;

/// A soma sai certa, depois de uma pausa
#[test]
fn soma_com_pausa() {
    let mut cx = Context::from_waker(Waker::noop());
    let mut tarefa = agendar(registrar(5));
    assert_eq!(tarefa.as_mut().poll(&mut cx), Poll::Pending);
    assert_eq!(tarefa.as_mut().poll(&mut cx), Poll::Ready(5));
}

/// Durante a pausa, a trava está livre para outra tarefa
#[test]
fn trava_livre_na_pausa() {
    let mut cx = Context::from_waker(Waker::noop());
    let mut a = agendar(registrar(2));
    let mut b = agendar(registrar(10));
    assert_eq!(a.as_mut().poll(&mut cx), Poll::Pending);
    assert!(TOTAL.try_lock().is_ok());
    assert_eq!(b.as_mut().poll(&mut cx), Poll::Pending);
    assert_eq!(a.as_mut().poll(&mut cx), Poll::Ready(2));
    assert_eq!(b.as_mut().poll(&mut cx), Poll::Ready(12));
}
