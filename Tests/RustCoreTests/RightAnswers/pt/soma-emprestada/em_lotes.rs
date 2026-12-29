use std::thread;

fn soma_em_duas(numeros: &[i32]) -> i64 {
    thread::scope(|s| {
        let handles: Vec<_> = numeros
            .chunks(numeros.len().div_ceil(2).max(1))
            .map(|c| s.spawn(move || c.iter().map(|x| i64::from(*x)).sum::<i64>()))
            .collect();
        handles.into_iter().map(|h| h.join().unwrap()).sum()
    })
}

fn main() {
    let numeros = vec![2, 4, 6, 8];
    println!("{} {}", soma_em_duas(&numeros), numeros.len());
}
