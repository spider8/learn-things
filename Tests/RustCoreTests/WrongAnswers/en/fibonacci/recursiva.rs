// Correct, but exponential: the 50th doesn't come out within 3 seconds.
fn fibonacci(n: u32) -> u64 {
    if n < 2 { n as u64 } else { fibonacci(n - 1) + fibonacci(n - 2) }
}

fn main() {}
