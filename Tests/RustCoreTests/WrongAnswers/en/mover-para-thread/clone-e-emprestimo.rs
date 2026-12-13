use std::thread;

// Clones the list, but the closure still borrows the copy.
fn sum_in_another_thread(numbers: Vec<i32>) -> i32 {
    let copy = numbers.clone();
    let handle = thread::spawn(|| copy.iter().sum::<i32>());
    handle.join().unwrap()
}

fn main() {}
