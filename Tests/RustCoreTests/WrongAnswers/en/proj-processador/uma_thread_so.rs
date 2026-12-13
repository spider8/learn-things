use std::thread::{self, JoinHandle, ThreadId};
#[derive(Debug, Clone, PartialEq, Eq)]
struct FileStats { name: String, lines: usize, words: usize, bytes: usize }
fn spawn_batches(arquivos: Vec<(String, String)>, _workers: usize) -> Vec<JoinHandle<(ThreadId, Vec<FileStats>)>> {
    if arquivos.is_empty() { return Vec::new(); }
    vec![thread::spawn(move || {
        let stats = arquivos.into_iter().map(|(nome, t)| FileStats { name: nome, lines: t.lines().count(), words: t.split_whitespace().count(), bytes: t.len() }).collect();
        (thread::current().id(), stats)
    })]
}
fn process_parallel(arquivos: Vec<(String, String)>, workers: usize) -> Vec<FileStats> {
    let mut all: Vec<_> = spawn_batches(arquivos, workers).into_iter().flat_map(|h| h.join().unwrap().1).collect();
    all.sort_by(|a, b| a.name.cmp(&b.name));
    all
}
