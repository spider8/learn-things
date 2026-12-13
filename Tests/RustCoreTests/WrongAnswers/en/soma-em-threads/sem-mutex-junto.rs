use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};

fn start_sums(numbers: Vec<i64>, parts: usize) -> Vec<JoinHandle<i64>> {
    let size = numbers.len().div_ceil(parts.max(1)).max(1);
    let mut threads = Vec::new();
    for chunk in numbers.chunks(size) {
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
    // Drops the handles before waiting for the threads.
    for _ in 0..threads {
        let counter = Arc::clone(&counter);
        thread::spawn(move || {
            for _ in 0..times {
                *counter.lock().unwrap() += 1;
            }
        });
    }
    Vec::new()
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
