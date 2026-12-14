use std::time::Instant;

fn medir<F: FnOnce() -> Vec<usize>>(nome: &str, f: F) {
    let inicio = Instant::now();
    let v = f();
    let tempo = inicio.elapsed();
    println!("{nome:<22} len={} cap={} tempo={tempo:?}", v.len(), v.capacity());
}

fn main() {
    const N: usize = 200_000;
    medir("Vec::new()", || {
        let mut v = Vec::new();
        for i in 0..N { v.push(i); }
        v
    });
    medir("Vec::with_capacity", || {
        let mut v = Vec::with_capacity(N);
        for i in 0..N { v.push(i); }
        v
    });
}
