use std::fmt::Write;
use std::time::Instant;

fn main() {
    const N: usize = 25_000;

    let t1 = Instant::now();
    let mut a = String::new();
    for i in 0..N {
        a.push_str(&format!("{i},"));
    }
    let d1 = t1.elapsed();

    let t2 = Instant::now();
    let mut b = String::with_capacity(N * 6);
    for i in 0..N {
        let _ = write!(&mut b, "{i},");
    }
    let d2 = t2.elapsed();

    assert_eq!(a, b);
    println!("push_str(&format!(...)): {d1:>10?} ({} bytes)", a.len());
    println!("with_capacity + write! : {d2:>10?} ({} bytes)", b.len());
}
