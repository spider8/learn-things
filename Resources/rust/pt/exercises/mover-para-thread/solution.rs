use std::thread;

fn somar_em_outra_thread(numeros: Vec<i32>) -> i32 {
    let handle = thread::spawn(move || numeros.iter().sum::<i32>());
    handle.join().unwrap()
}

fn main() {
    println!("{}", somar_em_outra_thread(vec![1, 2, 3]));
}
