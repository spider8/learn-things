use std::thread;

// Faça compilar: a thread usa a lista, mas pode durar mais que a função.

fn somar_em_outra_thread(numeros: Vec<i32>) -> i32 {
    let handle = thread::spawn(|| numeros.iter().sum::<i32>());
    handle.join().unwrap()
}

fn main() {
    println!("{}", somar_em_outra_thread(vec![1, 2, 3]));
}
