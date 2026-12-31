use std::thread::{self, JoinHandle, ThreadId};

fn double(v: Vec<i32>) -> JoinHandle<(ThreadId, Vec<i64>)> {
    let id = thread::current().id();
    thread::spawn(move || (id, v.into_iter().map(|x| i64::from(x) * 2).collect()))
}

fn main() {
    let h = double(vec![2, 3]);
    println!("{:?}", h.join().unwrap().1);
}
