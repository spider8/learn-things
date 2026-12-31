use std::thread;

// Clona a lista, mas a closure ainda pega a cópia emprestada.
fn sum_in_another_thread(numbers: Vec<i32>) -> i32 {
    let copy = numbers.clone();
    let handle = thread::spawn(|| copy.iter().sum::<i32>());
    handle.join().unwrap()
}

fn main() {}
