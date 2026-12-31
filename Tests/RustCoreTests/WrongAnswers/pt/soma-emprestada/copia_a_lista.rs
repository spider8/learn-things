use std::thread;

fn sum_in_two(numbers: &[i32]) -> i64 {
    let (left, right) = numbers.split_at(numbers.len() / 2);
    let right = right.to_vec();
    thread::scope(|s| {
        let a = s.spawn(|| left.iter().copied().map(i64::from).sum::<i64>());
        let b = s.spawn(|| right.iter().copied().map(i64::from).sum::<i64>());
        a.join().unwrap() + b.join().unwrap()
    })
}

fn main() {
    let numbers = vec![2, 4, 6, 8];
    println!("{} {}", sum_in_two(&numbers), numbers.len());
}
