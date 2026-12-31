fn count_to(n: u32) -> u32 {
    let mut counter = 0;
    for _ in 0..n {
        counter += 1;
    }
    counter
}

fn main() {
    println!("{}", count_to(3));
}
