use std::io::{self, BufRead};

fn main() {
    let mut linhas = 0usize;
    let mut palavras = 0usize;
    for (i, linha) in io::stdin().lock().lines().map_while(Result::ok).enumerate() {
        let texto = linha.trim();
        if texto.is_empty() {
            continue;
        }
        linhas += 1;
        palavras += texto.split_whitespace().count();
        println!("{:>2}: {}", i + 1, texto);
    }
    println!("---");
    println!("Linhas úteis: {linhas} | Palavras: {palavras}");
}
