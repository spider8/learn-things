use std::sync::mpsc::{self, Receiver};

fn receber(rx: Receiver<i32>) -> Vec<i32> {
    let mut v: Vec<_> = rx.iter().collect();
    v.sort();
    v
}

fn main() {
    let (tx, rx) = mpsc::channel();
    tx.send(9).unwrap();
    drop(tx);
    println!("{:?}", receber(rx));
}
