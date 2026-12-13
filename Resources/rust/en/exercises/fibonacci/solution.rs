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

fn main() {
    for n in 0..=10 {
        print!("{} ", fibonacci(n));
    }
    println!();
}
