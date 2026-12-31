fn next(n: u64) -> u64 {
    if n % 2 == 0 { n / 2 } else { 3 * n + 1 }
}

fn steps(n: u64) -> u32 {
    let mut current = n;
    let mut count = 0;
    while current != 1 {
        current = next(current);
        count += 1;
    }
    count
}

fn main() {
    println!("6 → {}", next(6));
    println!("27 chega a 1 em {} passos", steps(27));
}
