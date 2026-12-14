use std::io::{self, Read};

fn main() {
    let mut texto = String::new();
    let _ = io::stdin().read_to_string(&mut texto);
    let rel = playground::analisar(&texto, 5);
    println!("Linhas     : {}", rel.linhas);
    println!("Palavras   : {}", rel.palavras);
    println!("Caracteres : {}", rel.caracteres);
    println!("Top palavras:");
    for (palavra, freq) in rel.principais {
        println!("  {palavra:<14} {freq}");
    }
}
