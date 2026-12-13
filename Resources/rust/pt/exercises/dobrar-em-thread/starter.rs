use std::thread::{self, JoinHandle, ThreadId};

fn dobrar(v: Vec<i32>) -> JoinHandle<(ThreadId, Vec<i64>)> {
    thread::spawn(|| (thread::current().id(), Vec::new()))
}

fn main() {
    let h = dobrar(vec![2, 3]);
    println!("{:?}", h.join().unwrap().1);
}
