fn main() {
    let mut n = 27u64;
    let mut steps = 0;
    let end = loop {
        if n == 1 {
            break steps;
        }
        n = if n % 2 == 0 { n / 2 } else { 3 * n + 1 };
        steps += 1;
    };
    println!("Collatz de 27 chega a 1 em {end} passos");
}
