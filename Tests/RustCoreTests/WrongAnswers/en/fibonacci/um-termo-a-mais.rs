// Computes one term past the one asked for: at the 93rd, that term overflows u64.
fn fibonacci(n: u32) -> u64 {
    let mut previous = 0;
    let mut current = 1;
    for _ in 0..n {
        let next = previous + current;
        previous = current;
        current = next;
    }
    previous
}

fn main() {}
