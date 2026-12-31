use std::thread;

// Faça compilar: a thread usa a lista, mas pode durar mais que a função.

fn sum_in_another_thread(numbers: Vec<i32>) -> i32 {
    let handle = thread::spawn(|| numbers.iter().sum::<i32>());
    handle.join().unwrap()
}

fn main() {
    println!("{}", sum_in_another_thread(vec![1, 2, 3]));
}
