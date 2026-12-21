// try_iter only takes what has already arrived: it stops at the first pause.
use std::sync::mpsc::{self, Receiver};

fn receive(rx: Receiver<i32>) -> Vec<i32> {
    let mut v: Vec<_> = rx.try_iter().collect();
    v.sort();
    v
}

fn main() {}
