use std::fs;
use std::path::PathBuf;

fn main() {
    let base = std::env::temp_dir().join(format!("learnrust-par-{}", std::process::id()));
    let _ = fs::create_dir_all(&base);
    let amostras = [
        ("alpha.txt", "rust rapido seguro\nsegunda linha"),
        ("beta.txt", "threads canais mutex arc"),
        ("gamma.txt", "um\ndois\ntres\nquatro"),
        ("delta.txt", "processamento paralelo com join"),
    ];
    let mut caminhos: Vec<PathBuf> = Vec::new();
    for (nome, corpo) in amostras {
        let p = base.join(nome);
        fs::write(&p, corpo).unwrap();
        caminhos.push(p);
    }
    let resumos = playground::processar_arquivos(caminhos, 2);
    for r in &resumos {
        println!("{:<10} linhas={:<2} palavras={:<2} bytes={}", r.nome, r.linhas, r.palavras, r.bytes);
    }
    let total_palavras: usize = resumos.iter().map(|r| r.palavras).sum();
    println!("Total de palavras: {total_palavras}");
    let _ = fs::remove_dir_all(&base);
}
