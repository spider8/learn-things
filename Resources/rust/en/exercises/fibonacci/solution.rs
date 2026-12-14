fn fibonacci(n: u32) -> u64 {
    if n == 0 {
        return 0;
    }
    let mut previous = 0;
    let mut current = 1;
    for _ in 1..n {
        let next = previous + current;
        previous = current;
        current = next;
    }
    current
}

fn main() {
    for n in 0..=10 {
        print!("{} ", fibonacci(n));
    }
    println!();
}
