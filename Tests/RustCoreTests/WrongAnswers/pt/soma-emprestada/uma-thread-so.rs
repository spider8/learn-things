use std::thread;

fn soma_em_duas(numeros: &[i32]) -> i64 {
    thread::scope(|s| {
        let tudo = s.spawn(|| numeros.iter().copied().map(i64::from).sum::<i64>());
        tudo.join().unwrap()
    })
}

fn main() {
    let numeros = vec![2, 4, 6, 8];
    println!("{} {}", soma_em_duas(&numeros), numeros.len());
}
