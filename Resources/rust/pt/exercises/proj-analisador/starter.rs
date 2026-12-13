use std::collections::HashMap;

#[derive(Debug, PartialEq, Eq)]
struct RelatorioTexto {
    linhas: usize,
    palavras: usize,
    caracteres: usize,
    principais: Vec<(String, usize)>,
}

fn analisar(texto: &str, top: usize) -> RelatorioTexto {
    let _ = (texto, top, HashMap::<String, usize>::new());
    RelatorioTexto {
        linhas: 0,
        palavras: 0,
        caracteres: 0,
        principais: Vec::new(),
    }
}

fn main() {
    println!("{:?}", analisar("Café, café! Rust.", 2));
}
