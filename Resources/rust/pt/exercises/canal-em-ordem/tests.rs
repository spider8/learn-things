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

/// Envio com encontro direto
#[test]
fn caso_3() {
    let (tx, rx) = mpsc::sync_channel(0);
    let h = std::thread::spawn(move || tx.send(7));
    assert_eq!(receber(rx), [7]);
    h.join().unwrap().unwrap();
}
