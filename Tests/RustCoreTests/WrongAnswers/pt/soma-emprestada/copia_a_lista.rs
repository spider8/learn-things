use std::thread;

fn soma_em_duas(numeros: &[i32]) -> i64 {
    let (esquerda, direita) = numeros.split_at(numeros.len() / 2);
    let direita = direita.to_vec();
    thread::scope(|s| {
        let a = s.spawn(|| esquerda.iter().copied().map(i64::from).sum::<i64>());
        let b = s.spawn(|| direita.iter().copied().map(i64::from).sum::<i64>());
        a.join().unwrap() + b.join().unwrap()
    })
}

fn main() {
    let numeros = vec![2, 4, 6, 8];
    println!("{} {}", soma_em_duas(&numeros), numeros.len());
}
