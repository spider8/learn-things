use std::thread::{self, JoinHandle, ThreadId};

fn double(v: Vec<i32>) -> JoinHandle<(ThreadId, Vec<i64>)> {
    thread::spawn(|| (thread::current().id(), Vec::new()))
}

fn main() {
    let h = double(vec![2, 3]);
    println!("{:?}", h.join().unwrap().1);
}
