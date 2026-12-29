use std::future::Future;
use std::pin::Pin;
use std::sync::Mutex;
use std::task::{Context, Poll};

// Faça compilar mexendo só em `registrar`: `agendar` pede um futuro que possa
// mudar de thread, e este guarda uma trava durante a espera.

static TOTAL: Mutex<i32> = Mutex::new(0);

async fn registrar(n: i32) -> i32 {
    let mut total = TOTAL.lock().unwrap();
    *total += n;
    let agora = *total;
    Pausa(false).await;
    agora
}

fn agendar<F>(futuro: F) -> Pin<Box<dyn Future<Output = F::Output> + Send>>
where
    F: Future + Send + 'static,
{
    Box::pin(futuro)
}

struct Pausa(bool);

impl Future for Pausa {
    type Output = ();

    fn poll(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<()> {
        if self.0 {
            return Poll::Ready(());
        }
        self.0 = true;
        cx.waker().wake_by_ref();
        Poll::Pending
    }
}

fn main() {
    let _ = agendar(registrar(1));
}
