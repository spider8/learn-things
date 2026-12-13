use std::thread::{self, JoinHandle, ThreadId};

#[derive(Debug, Clone, PartialEq, Eq)]
struct ResumoArquivo {
    nome: String,
    linhas: usize,
    palavras: usize,
    bytes: usize,
}

fn iniciar_lotes(
    arquivos: Vec<(String, String)>,
    workers: usize,
) -> Vec<JoinHandle<(ThreadId, Vec<ResumoArquivo>)>> {
    if arquivos.is_empty() { return Vec::new(); }
    let n = workers.max(1).min(arquivos.len());
    let chunk_size = arquivos.len().div_ceil(n);
    let mut iter = arquivos.into_iter();
    let mut handles = Vec::new();
    while handles.len() < n {
        let batch: Vec<_> = iter.by_ref().take(chunk_size).collect();
        if batch.is_empty() { break; }
        handles.push(thread::spawn(move || {
            let stats = batch.into_iter().map(|(nome, texto)| ResumoArquivo {
                nome: nome,
                linhas: texto.lines().count(),
                palavras: texto.split_whitespace().count(),
                bytes: texto.len(),
            }).collect();
            (thread::current().id(), stats)
        }));
    }
    handles
}

fn processar_em_paralelo(
    arquivos: Vec<(String, String)>,
    workers: usize,
) -> Vec<ResumoArquivo> {
    let mut all: Vec<ResumoArquivo> = iniciar_lotes(arquivos, workers)
        .into_iter()
        .flat_map(|h| h.join().unwrap().1)
        .collect();
    all.sort_by(|a, b| a.nome.cmp(&b.nome));
    all
}

fn main() {
    let entrada = vec![("b.txt".into(), "um dois".into()), ("a.txt".into(), "três".into())];
    println!("{:?}", processar_em_paralelo(entrada, 2));
}
