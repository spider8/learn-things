use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};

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

fn soma_em_partes(numeros: Vec<i64>, _: usize) -> i64 {
    numeros.iter().sum()
}

fn contar_juntos(threads: usize, vezes: usize) -> usize {
    threads * vezes
}

fn main() {}
