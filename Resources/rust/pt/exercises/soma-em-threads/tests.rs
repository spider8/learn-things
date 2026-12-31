use super::*;
use std::sync::{Arc, Mutex};

/// A soma em partes é a soma de tudo
#[test]
fn sum() {
    let numbers: Vec<i64> = (1..=1000).collect();
    assert_eq!(sum_in_parts(numbers, 4), 500_500);
}

/// Partes que não dividem certo também funcionam
#[test]
fn uneven_parts() {
    assert_eq!(sum_in_parts(vec![1, 2, 3, 4, 5, 6, 7], 3), 28);
    assert_eq!(sum_in_parts(vec![10, 20], 5), 30);
}

/// Uma lista vazia soma zero
#[test]
fn empty() {
    assert_eq!(sum_in_parts(Vec::new(), 4), 0);
}

/// Cada thread conta as suas vezes, e nenhuma se perde
#[test]
fn counter() {
    assert_eq!(count_together(8, 1000), 8000);
    assert_eq!(count_together(1, 5), 5);
}

/// Sem threads, nada é contado
#[test]
fn no_threads() {
    assert_eq!(count_together(0, 100), 0);
}

/// Uma thread por bloco devolve a soma daquele bloco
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

/// As threads incrementam o contador recebido sem zerá-lo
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

/// Com tantas partes quanto números, cada thread fica com um
#[test]
fn one_number_per_thread() {
    let handles = start_sums(vec![3, 4], 2);
    let sums: Vec<_> = handles.into_iter().map(|h| h.join().unwrap()).collect();
    assert_eq!(sums, vec![3, 4]);
}
