use std::future::Future;
use std::pin::Pin;
use std::sync::Mutex;
use std::task::{Context, Poll};

static TOTAL: Mutex<i32> = Mutex::new(0);

async fn record(n: i32) -> i32 {
    let now = {
        let mut total = TOTAL.lock().unwrap();
        *total += n;
        *total
    };
    Pause(false).await;
    now
}

fn schedule<F>(future: F) -> Pin<Box<dyn Future<Output = F::Output> + Send>>
where
    F: Future + Send + 'static,
{
    Box::pin(future)
}

struct Pause(bool);

impl Future for Pause {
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
    let _ = schedule(record(1));
}
