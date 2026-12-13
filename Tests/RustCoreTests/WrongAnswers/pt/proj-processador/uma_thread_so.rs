use std::thread::{self, JoinHandle, ThreadId};
#[derive(Debug, Clone, PartialEq, Eq)]
struct ResumoArquivo { nome: String, linhas: usize, palavras: usize, bytes: usize }
fn iniciar_lotes(arquivos: Vec<(String, String)>, _workers: usize) -> Vec<JoinHandle<(ThreadId, Vec<ResumoArquivo>)>> {
    if arquivos.is_empty() { return Vec::new(); }
    vec![thread::spawn(move || {
        let stats = arquivos.into_iter().map(|(nome, t)| ResumoArquivo { nome: nome, linhas: t.lines().count(), palavras: t.split_whitespace().count(), bytes: t.len() }).collect();
        (thread::current().id(), stats)
    })]
}
fn processar_em_paralelo(arquivos: Vec<(String, String)>, workers: usize) -> Vec<ResumoArquivo> {
    let mut all: Vec<_> = iniciar_lotes(arquivos, workers).into_iter().flat_map(|h| h.join().unwrap().1).collect();
    all.sort_by(|a, b| a.nome.cmp(&b.nome));
    all
}
