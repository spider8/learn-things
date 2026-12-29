use std::future::Future;
use std::pin::Pin;
use std::sync::Mutex;
use std::task::{Context, Poll};

// Make it compile by changing only `record`: `schedule` asks for a future that
// can change threads, and this one holds a lock while it waits.

static TOTAL: Mutex<i32> = Mutex::new(0);

async fn record(n: i32) -> i32 {
    let mut total = TOTAL.lock().unwrap();
    *total += n;
    let now = *total;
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
