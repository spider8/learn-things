use std::time::Instant;

fn measure<F: FnOnce() -> Vec<usize>>(label: &str, f: F) {
    let start = Instant::now();
    let v = f();
    let elapsed = start.elapsed();
    println!("{label:<22} len={} cap={} tempo={elapsed:?}", v.len(), v.capacity());
}

fn main() {
    const N: usize = 200_000;
    measure("Vec::new()", || {
        let mut v = Vec::new();
        for i in 0..N { v.push(i); }
        v
    });
    measure("Vec::with_capacity", || {
        let mut v = Vec::with_capacity(N);
        for i in 0..N { v.push(i); }
        v
    });
}
