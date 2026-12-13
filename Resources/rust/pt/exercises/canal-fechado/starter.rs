fn main() {
    use std::sync::mpsc;
    let (tx, rx) = mpsc::channel();
    tx.send(7).unwrap();
    drop(tx);
    println!("{:?} {:?}", rx.recv().ok(), rx.recv().ok());
}
