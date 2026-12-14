use std::fs;
use std::path::PathBuf;
use std::thread;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResumoArquivo {
    pub nome: String,
    pub linhas: usize,
    pub palavras: usize,
    pub bytes: usize,
}

pub fn processar_arquivos(caminhos: Vec<PathBuf>, workers: usize) -> Vec<ResumoArquivo> {
    if caminhos.is_empty() { return Vec::new(); }
    let n = workers.max(1).min(caminhos.len());
    let tam = caminhos.len().div_ceil(n);
    let mut iter = caminhos.into_iter();
    let mut handles = Vec::new();
    while handles.len() < n {
        let lote: Vec<PathBuf> = iter.by_ref().take(tam).collect();
        if lote.is_empty() { break; }
        handles.push(thread::spawn(move || {
            lote.into_iter().filter_map(|p| {
                let texto = fs::read_to_string(&p).ok()?;
                let nome = p.file_name()?.to_string_lossy().into_owned();
                Some(ResumoArquivo {
                    nome,
                    linhas: texto.lines().count(),
                    palavras: texto.split_whitespace().count(),
                    bytes: texto.len(),
                })
            }).collect::<Vec<_>>()
        }));
    }
    let mut todos: Vec<_> = handles.into_iter().flat_map(|h| h.join().unwrap()).collect();
    todos.sort_by(|a, b| a.nome.cmp(&b.nome));
    todos
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn processa_e_ordena() {
        let dir = std::env::temp_dir().join(format!("learnrust-test-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        let a = dir.join("z.txt");
        let b = dir.join("a.txt");
        fs::write(&a, "um dois\ntres").unwrap();
        fs::write(&b, "quatro").unwrap();
        let res = processar_arquivos(vec![a, b], 2);
        let _ = fs::remove_dir_all(&dir);
        assert_eq!(res.len(), 2);
        assert_eq!(res[0].nome, "a.txt");
        assert_eq!(res[1].palavras, 3);
    }
}
