use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};

// Implemente as duas funções abaixo. Devolva os handles sem chamar join.

fn iniciar_somas(numeros: Vec<i64>, partes: usize) -> Vec<JoinHandle<i64>> {
    Vec::new()
}

fn iniciar_contagem(
    contador: Arc<Mutex<usize>>,
    threads: usize,
    vezes: usize,
) -> Vec<JoinHandle<()>> {
    Vec::new()
}

// Estas funções já estão prontas. Elas esperam as threads terminarem.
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
