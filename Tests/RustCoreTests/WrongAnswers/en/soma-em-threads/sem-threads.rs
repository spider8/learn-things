use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};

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

fn sum_in_parts(numbers: Vec<i64>, _: usize) -> i64 {
    numbers.iter().sum()
}

fn count_together(threads: usize, times: usize) -> usize {
    threads * times
}

fn main() {}
