// Arredonda o lote para baixo: 5 arquivos em 2 workers viram 3 threads.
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
    let chunk_size = (files.len() / workers.max(1)).max(1);
    let mut iter = files.into_iter().peekable();
    let mut handles = Vec::new();
    while iter.peek().is_some() {
        let batch: Vec<_> = iter.by_ref().take(chunk_size).collect();
        handles.push(thread::spawn(move || {
            let stats = batch.into_iter().map(|(name, text)| FileStats {
                name,
                lines: text.lines().count(),
                words: text.split_whitespace().count(),
                bytes: text.len(),
            }).collect();
            (thread::current().id(), stats)
        }));
    }
    handles
}

fn process_parallel(
    files: Vec<(String, String)>,
    workers: usize,
) -> Vec<FileStats> {
    let mut all: Vec<FileStats> = spawn_batches(files, workers)
        .into_iter()
        .flat_map(|h| h.join().unwrap().1)
        .collect();
    all.sort_by(|a, b| a.name.cmp(&b.name));
    all
}

fn main() {
    let input = vec![("b.txt".into(), "um dois".into()), ("a.txt".into(), "três".into())];
    println!("{:?}", process_parallel(input, 2));
}
