use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};

fn start_sums(numbers: Vec<i64>, parts: usize) -> Vec<JoinHandle<i64>> {
    // Drops the last chunk when the division has a remainder.
    let size = (numbers.len() / parts.max(1)).max(1);
    let mut threads = Vec::new();
    for chunk in numbers.chunks(size).take(parts) {
        let chunk = chunk.to_vec();
        threads.push(thread::spawn(move || chunk.iter().sum::<i64>()));
    }
    threads
}

fn start_counting(
    counter: Arc<Mutex<usize>>,
    threads: usize,
    times: usize,
) -> Vec<JoinHandle<()>> {
    let mut handles = Vec::new();
    for _ in 0..threads {
        let counter = Arc::clone(&counter);
        handles.push(thread::spawn(move || {
            for _ in 0..times {
                *counter.lock().unwrap() += 1;
            }
        }));
    }
    handles
}

fn sum_in_parts(numbers: Vec<i64>, parts: usize) -> i64 {
    start_sums(numbers, parts).into_iter().map(|h| h.join().unwrap()).sum()
}

fn count_together(threads: usize, times: usize) -> usize {
    let counter = Arc::new(Mutex::new(0));
    let handles = start_counting(Arc::clone(&counter), threads, times);
    for h in handles {
        h.join().unwrap();
    }
    let total = *counter.lock().unwrap();
    total
}

fn main() {}
