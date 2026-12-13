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
    let _ = (arquivos, workers, thread::current().id());
    Vec::new()
}

fn processar_em_paralelo(
    arquivos: Vec<(String, String)>,
    workers: usize,
) -> Vec<ResumoArquivo> {
    let _ = (arquivos, workers);
    Vec::new()
}

fn main() {
    let entrada = vec![("b.txt".into(), "um dois".into()), ("a.txt".into(), "três".into())];
    println!("{:?}", processar_em_paralelo(entrada, 2));
}
