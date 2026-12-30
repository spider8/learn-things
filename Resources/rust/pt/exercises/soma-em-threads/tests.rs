use super::*;
use std::sync::{Arc, Mutex};

/// A soma em partes é a soma de tudo
#[test]
fn soma() {
    let numeros: Vec<i64> = (1..=1000).collect();
    assert_eq!(soma_em_partes(numeros, 4), 500_500);
}

/// Partes que não dividem certo também funcionam
#[test]
fn partes_desiguais() {
    assert_eq!(soma_em_partes(vec![1, 2, 3, 4, 5, 6, 7], 3), 28);
    assert_eq!(soma_em_partes(vec![10, 20], 5), 30);
}

/// Uma lista vazia soma zero
#[test]
fn vazia() {
    assert_eq!(soma_em_partes(Vec::new(), 4), 0);
}

/// Cada thread conta as suas vezes, e nenhuma se perde
#[test]
fn contador() {
    assert_eq!(contar_juntos(8, 1000), 8000);
    assert_eq!(contar_juntos(1, 5), 5);
}

/// Sem threads, nada é contado
#[test]
fn sem_threads() {
    assert_eq!(contar_juntos(0, 100), 0);
}

/// Uma thread por bloco devolve a soma daquele bloco
#[test]
fn somas_parciais() {
    let handles: Vec<std::thread::JoinHandle<i64>> = iniciar_somas(vec![2, -1, 5, 4, 7], 3);
    assert_eq!(handles.len(), 3);
    let somas: Vec<_> = handles.into_iter().map(|h| h.join().unwrap()).collect();
    assert_eq!(somas, vec![1, 9, 7]);
    assert!(iniciar_somas(vec![], 4).is_empty());
    let mut handles = iniciar_somas(vec![3, 4], 0);
    assert_eq!(handles.len(), 1);
    assert_eq!(handles.pop().unwrap().join().unwrap(), 7);
}

/// As threads incrementam o contador recebido sem zerá-lo
#[test]
fn contador_compartilhado() {
    let contador = Arc::new(Mutex::new(7));
    let handles: Vec<std::thread::JoinHandle<()>> = iniciar_contagem(Arc::clone(&contador), 3, 10);
    assert_eq!(handles.len(), 3);
    for h in handles {
        h.join().unwrap();
    }
    assert_eq!(*contador.lock().unwrap(), 37);
    assert!(iniciar_contagem(contador, 0, 10).is_empty());
}

/// Com tantas partes quanto números, cada thread fica com um
#[test]
fn um_numero_por_thread() {
    let handles = iniciar_somas(vec![3, 4], 2);
    let somas: Vec<_> = handles.into_iter().map(|h| h.join().unwrap()).collect();
    assert_eq!(somas, vec![3, 4]);
}
