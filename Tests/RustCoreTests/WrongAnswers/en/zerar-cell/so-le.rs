// Reads the count and forgets to reset it.
use std::cell::Cell;

fn close(n: &Cell<u32>) -> u32 {
    n.get()
}

fn main() {}
