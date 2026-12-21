use super::*;

/// Dois remetentes, três mensagens
#[test]
fn caso_1() {
    let (tx, rx) = mpsc::channel();
    let b = tx.clone();
    tx.send(5).unwrap();
    b.send(-3).unwrap();
    drop(tx);
    b.send(5).unwrap();
    drop(b);
    assert_eq!(receber(rx), [-3, 5, 5]);
}

/// Canal fechado vazio
#[test]
fn caso_2() {
    let (tx, rx) = mpsc::channel();
    drop(tx);
    assert!(receber(rx).is_empty());
}

/// Num canal sem fila, cada mensagem chega depois de uma espera
#[test]
fn caso_3() {
    let (tx, rx) = mpsc::sync_channel(0);
    let h = std::thread::spawn(move || (0..100).all(|n| tx.send(n).is_ok()));
    assert_eq!(receber(rx), (0..100).collect::<Vec<_>>());
    assert!(h.join().unwrap());
}
