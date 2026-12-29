use std::thread;

fn sum_in_two(numbers: &[i32]) -> i64 {
    thread::scope(|_| numbers.iter().copied().map(i64::from).sum())
}

fn main() {
    let numbers = vec![2, 4, 6, 8];
    println!("{} {}", sum_in_two(&numbers), numbers.len());
}
