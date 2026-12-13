use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};

fn iniciar_somas(numeros: Vec<i64>, partes: usize) -> Vec<JoinHandle<i64>> {
    let tamanho = numeros.len().div_ceil(partes.max(1)).max(1);
    let mut threads = Vec::new();
    for pedaco in numeros.chunks(tamanho) {
        let pedaco = pedaco.to_vec();
        threads.push(thread::spawn(move || pedaco.iter().sum::<i64>()));
    }
    threads
}

fn iniciar_contagem(
    contador: Arc<Mutex<usize>>,
    threads: usize,
    vezes: usize,
) -> Vec<JoinHandle<()>> {
    let mut handles = Vec::new();
    for _ in 0..threads {
        let contador = Arc::clone(&contador);
        handles.push(thread::spawn(move || {
            for _ in 0..vezes {
                *contador.lock().unwrap() += 1;
            }
        }));
    }
    handles
}

fn soma_em_partes(numeros: Vec<i64>, partes: usize) -> i64 {
    iniciar_somas(numeros, partes).into_iter().map(|h| h.join().unwrap()).sum()
}

fn contar_juntos(threads: usize, vezes: usize) -> usize {
    let contador = Arc::new(Mutex::new(0));
    let handles = iniciar_contagem(Arc::clone(&contador), threads, vezes);
    for h in handles {
        h.join().unwrap();
    }
    let total = *contador.lock().unwrap();
    total
}

fn main() {
    let numeros: Vec<i64> = (1..=1000).collect();
    println!("{}", soma_em_partes(numeros, 4));
    println!("{}", contar_juntos(4, 250));
}
