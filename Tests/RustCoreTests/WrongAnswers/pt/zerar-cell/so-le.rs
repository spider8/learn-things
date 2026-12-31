// Lê o total e esquece de zerar.
use std::cell::Cell;

fn close(n: &Cell<u32>) -> u32 {
    n.get()
}

fn main() {}
