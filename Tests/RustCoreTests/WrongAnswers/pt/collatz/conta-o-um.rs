fn next(n: u64) -> u64 {
    if n % 2 == 0 { n / 2 } else { 3 * n + 1 }
}

// Conta também o próprio número de partida.
fn steps(n: u64) -> u32 {
    let mut current = n;
    let mut count = 1;
    while current != 1 {
        current = next(current);
        count += 1;
    }
    count
}

fn main() {}
