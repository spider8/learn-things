use std::thread::{self, JoinHandle, ThreadId};

#[derive(Debug, Clone, PartialEq, Eq)]
struct FileStats {
    name: String,
    lines: usize,
    words: usize,
    bytes: usize,
}

fn spawn_batches(
    arquivos: Vec<(String, String)>,
    workers: usize,
) -> Vec<JoinHandle<(ThreadId, Vec<FileStats>)>> {
    let _ = (arquivos, workers, thread::current().id());
    Vec::new()
}

fn process_parallel(
    arquivos: Vec<(String, String)>,
    workers: usize,
) -> Vec<FileStats> {
    let _ = (arquivos, workers);
    Vec::new()
}

fn main() {
    let entrada = vec![("b.txt".into(), "one two".into()), ("a.txt".into(), "three".into())];
    println!("{:?}", process_parallel(entrada, 2));
}
