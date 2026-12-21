// Sem desempate, a ordem é a do HashMap e muda a cada execução.
use std::collections::HashMap;

#[derive(Debug, PartialEq, Eq)]
struct RelatorioTexto {
    linhas: usize,
    palavras: usize,
    caracteres: usize,
    principais: Vec<(String, usize)>,
}

fn analisar(texto: &str, top: usize) -> RelatorioTexto {
    let mut freq: HashMap<String, usize> = HashMap::new();
    let mut total = 0usize;
    for raw in texto.split_whitespace() {
        let word = raw.trim_matches(|c: char| !c.is_alphanumeric()).to_lowercase();
        if !word.is_empty() {
            total += 1;
            *freq.entry(word).or_insert(0) += 1;
        }
    }
    let mut ranking: Vec<(String, usize)> = freq.into_iter().collect();
    ranking.sort_by(|a, b| b.1.cmp(&a.1));
    ranking.truncate(top);
    RelatorioTexto {
        linhas: texto.lines().count(),
        palavras: total,
        caracteres: texto.chars().count(),
        principais: ranking,
    }
}

fn main() {
    println!("{:?}", analisar("Café, café! Rust.", 2));
}
