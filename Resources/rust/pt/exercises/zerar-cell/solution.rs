use std::cell::Cell;

fn fechar(n: &Cell<u32>) -> u32 {
    n.replace(0)
}

fn main() {
    let n = Cell::new(7);
    println!("{}", fechar(&n));
}
