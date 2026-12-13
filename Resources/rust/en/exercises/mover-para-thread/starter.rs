use std::thread;

// Make it compile: the thread uses the list, but it may outlast the function.

fn sum_in_another_thread(numbers: Vec<i32>) -> i32 {
    let handle = thread::spawn(|| numbers.iter().sum::<i32>());
    handle.join().unwrap()
}

fn main() {
    println!("{}", sum_in_another_thread(vec![1, 2, 3]));
}
