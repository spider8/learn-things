// try_iter leva só o que já chegou: para na primeira pausa.
use std::sync::mpsc::{self, Receiver};

fn receber(rx: Receiver<i32>) -> Vec<i32> {
    let mut v: Vec<_> = rx.try_iter().collect();
    v.sort();
    v
}

fn main() {}
