// Arredonda o lote para baixo: 5 arquivos em 2 workers viram 3 threads.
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
    let tamanho = (arquivos.len() / workers.max(1)).max(1);
    let mut iter = arquivos.into_iter().peekable();
    let mut handles = Vec::new();
    while iter.peek().is_some() {
        let lote: Vec<_> = iter.by_ref().take(tamanho).collect();
        handles.push(thread::spawn(move || {
            let resumos = lote.into_iter().map(|(nome, texto)| ResumoArquivo {
                nome,
                linhas: texto.lines().count(),
                palavras: texto.split_whitespace().count(),
                bytes: texto.len(),
            }).collect();
            (thread::current().id(), resumos)
        }));
    }
    handles
}

fn processar_em_paralelo(
    arquivos: Vec<(String, String)>,
    workers: usize,
) -> Vec<ResumoArquivo> {
    let mut todos: Vec<ResumoArquivo> = iniciar_lotes(arquivos, workers)
        .into_iter()
        .flat_map(|h| h.join().unwrap().1)
        .collect();
    todos.sort_by(|a, b| a.nome.cmp(&b.nome));
    todos
}

fn main() {
    let entrada = vec![("b.txt".into(), "um dois".into()), ("a.txt".into(), "três".into())];
    println!("{:?}", processar_em_paralelo(entrada, 2));
}
