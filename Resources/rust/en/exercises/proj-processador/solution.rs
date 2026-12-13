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
    if arquivos.is_empty() { return Vec::new(); }
    let n = workers.max(1).min(arquivos.len());
    let chunk_size = arquivos.len().div_ceil(n);
    let mut iter = arquivos.into_iter();
    let mut handles = Vec::new();
    while handles.len() < n {
        let batch: Vec<_> = iter.by_ref().take(chunk_size).collect();
        if batch.is_empty() { break; }
        handles.push(thread::spawn(move || {
            let stats = batch.into_iter().map(|(nome, texto)| FileStats {
                name: nome,
                lines: texto.lines().count(),
                words: texto.split_whitespace().count(),
                bytes: texto.len(),
            }).collect();
            (thread::current().id(), stats)
        }));
    }
    handles
}

fn process_parallel(
    arquivos: Vec<(String, String)>,
    workers: usize,
) -> Vec<FileStats> {
    let mut all: Vec<FileStats> = spawn_batches(arquivos, workers)
        .into_iter()
        .flat_map(|h| h.join().unwrap().1)
        .collect();
    all.sort_by(|a, b| a.name.cmp(&b.name));
    all
}

fn main() {
    let entrada = vec![("b.txt".into(), "one two".into()), ("a.txt".into(), "three".into())];
    println!("{:?}", process_parallel(entrada, 2));
}
