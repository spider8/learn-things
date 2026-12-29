use std::thread;

fn soma_em_duas(numeros: &[i32]) -> i64 {
    numeros.len() as i64
}

fn main() {
    let numeros = vec![2, 4, 6, 8];
    println!("{} {}", soma_em_duas(&numeros), numeros.len());
}
