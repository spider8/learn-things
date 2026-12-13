use std::thread;

// Clona a lista, mas a closure ainda pega a cópia emprestada.
fn somar_em_outra_thread(numeros: Vec<i32>) -> i32 {
    let copia = numeros.clone();
    let handle = thread::spawn(|| copia.iter().sum::<i32>());
    handle.join().unwrap()
}

fn main() {}
