fn main() {
    let mut n = 27u64;
    let mut passos = 0;
    let fim = loop {
        if n == 1 {
            break passos;
        }
        n = if n % 2 == 0 { n / 2 } else { 3 * n + 1 };
        passos += 1;
    };
    println!("Collatz de 27 chega a 1 em {fim} passos");
}
