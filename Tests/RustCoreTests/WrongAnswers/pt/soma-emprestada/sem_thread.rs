use std::thread;

fn soma_em_duas(numeros: &[i32]) -> i64 {
    thread::scope(|_| numeros.iter().copied().map(i64::from).sum())
}

fn main() {
    let numeros = vec![2, 4, 6, 8];
    println!("{} {}", soma_em_duas(&numeros), numeros.len());
}
