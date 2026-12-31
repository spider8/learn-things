use std::thread;

fn sum_in_two(numbers: &[i32]) -> i64 {
    numbers.len() as i64
}

fn main() {
    let numbers = vec![2, 4, 6, 8];
    println!("{} {}", sum_in_two(&numbers), numbers.len());
}
