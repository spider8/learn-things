use super::*;

/// Two senders, three messages
#[test]
fn case_1() {
    let (tx, rx) = mpsc::channel();
    let b = tx.clone();
    tx.send(5).unwrap();
    b.send(-3).unwrap();
    drop(tx);
    b.send(5).unwrap();
    drop(b);
    assert_eq!(receive(rx), [-3, 5, 5]);
}

/// Empty closed channel
#[test]
fn case_2() {
    let (tx, rx) = mpsc::channel();
    drop(tx);
    assert!(receive(rx).is_empty());
}

/// Rendezvous send
#[test]
fn case_3() {
    let (tx, rx) = mpsc::sync_channel(0);
    let h = std::thread::spawn(move || tx.send(7));
    assert_eq!(receive(rx), [7]);
    h.join().unwrap().unwrap();
}
