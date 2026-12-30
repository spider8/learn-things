use std::thread;

fn sum_in_two(numbers: &[i32]) -> i64 {
    thread::scope(|s| {
        let all = s.spawn(|| numbers.iter().copied().map(i64::from).sum::<i64>());
        all.join().unwrap()
    })
}

fn main() {
    let numbers = vec![2, 4, 6, 8];
    println!("{} {}", sum_in_two(&numbers), numbers.len());
}
