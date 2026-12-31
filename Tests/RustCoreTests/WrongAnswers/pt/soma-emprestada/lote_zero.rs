use std::thread;

fn sum_in_two(numbers: &[i32]) -> i64 {
    thread::scope(|s| {
        let handles: Vec<_> = numbers
            .chunks(numbers.len() / 2)
            .map(|c| s.spawn(move || c.iter().map(|x| i64::from(*x)).sum::<i64>()))
            .collect();
        handles.into_iter().map(|h| h.join().unwrap()).sum()
    })
}

fn main() {
    let numbers = vec![2, 4, 6, 8];
    println!("{} {}", sum_in_two(&numbers), numbers.len());
}
