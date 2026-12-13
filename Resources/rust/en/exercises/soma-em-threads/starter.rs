use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};

// Implement both functions below. Return the handles without calling join.

fn start_sums(numbers: Vec<i64>, parts: usize) -> Vec<JoinHandle<i64>> {
    Vec::new()
}

fn start_counting(
    counter: Arc<Mutex<usize>>,
    threads: usize,
    times: usize,
) -> Vec<JoinHandle<()>> {
    Vec::new()
}

// These functions are ready to use. They wait for the threads to finish.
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

fn main() {
    let numbers: Vec<i64> = (1..=1000).collect();
    println!("{}", sum_in_parts(numbers, 4));
    println!("{}", count_together(4, 250));
}
