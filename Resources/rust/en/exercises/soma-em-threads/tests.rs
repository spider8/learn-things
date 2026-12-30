use super::*;
use std::sync::{Arc, Mutex};

/// The sum in parts is the sum of everything
#[test]
fn sum() {
    let numbers: Vec<i64> = (1..=1000).collect();
    assert_eq!(sum_in_parts(numbers, 4), 500_500);
}

/// Parts that don't divide evenly work too
#[test]
fn uneven_parts() {
    assert_eq!(sum_in_parts(vec![1, 2, 3, 4, 5, 6, 7], 3), 28);
    assert_eq!(sum_in_parts(vec![10, 20], 5), 30);
}

/// An empty list sums to zero
#[test]
fn empty() {
    assert_eq!(sum_in_parts(Vec::new(), 4), 0);
}

/// Each thread counts its own times, and none are lost
#[test]
fn counter() {
    assert_eq!(count_together(8, 1000), 8000);
    assert_eq!(count_together(1, 5), 5);
}

/// With no threads, nothing is counted
#[test]
fn no_threads() {
    assert_eq!(count_together(0, 100), 0);
}

/// One thread per chunk returns its partial sum
#[test]
fn partial_sums() {
    let handles: Vec<std::thread::JoinHandle<i64>> = start_sums(vec![2, -1, 5, 4, 7], 3);
    assert_eq!(handles.len(), 3);
    let sums: Vec<_> = handles.into_iter().map(|h| h.join().unwrap()).collect();
    assert_eq!(sums, vec![1, 9, 7]);
    assert!(start_sums(vec![], 4).is_empty());
    let mut handles = start_sums(vec![3, 4], 0);
    assert_eq!(handles.len(), 1);
    assert_eq!(handles.pop().unwrap().join().unwrap(), 7);
}

/// The threads increment the supplied counter without resetting it
#[test]
fn shared_counter() {
    let counter = Arc::new(Mutex::new(7));
    let handles: Vec<std::thread::JoinHandle<()>> = start_counting(Arc::clone(&counter), 3, 10);
    assert_eq!(handles.len(), 3);
    for h in handles {
        h.join().unwrap();
    }
    assert_eq!(*counter.lock().unwrap(), 37);
    assert!(start_counting(counter, 0, 10).is_empty());
}

/// With as many parts as numbers, each thread gets one
#[test]
fn one_number_per_thread() {
    let handles = start_sums(vec![3, 4], 2);
    let sums: Vec<_> = handles.into_iter().map(|h| h.join().unwrap()).collect();
    assert_eq!(sums, vec![3, 4]);
}
