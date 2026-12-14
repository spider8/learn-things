use std::thread::{self, JoinHandle, ThreadId};

#[derive(Debug, Clone, PartialEq, Eq)]
struct FileStats {
    name: String,
    lines: usize,
    words: usize,
    bytes: usize,
}

fn spawn_batches(
    files: Vec<(String, String)>,
    workers: usize,
) -> Vec<JoinHandle<(ThreadId, Vec<FileStats>)>> {
    let _ = (files, workers, thread::current().id());
    Vec::new()
}

fn process_parallel(
    files: Vec<(String, String)>,
    workers: usize,
) -> Vec<FileStats> {
    let _ = (files, workers);
    Vec::new()
}

fn main() {
    let input = vec![("b.txt".into(), "one two".into()), ("a.txt".into(), "three".into())];
    println!("{:?}", process_parallel(input, 2));
}
