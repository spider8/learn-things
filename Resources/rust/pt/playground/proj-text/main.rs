use std::io::{self, Read};

fn main() {
    let mut text = String::new();
    let _ = io::stdin().read_to_string(&mut text);
    let report = playground::analyze(&text, 5);
    println!("Linhas     : {}", report.lines);
    println!("Palavras   : {}", report.words);
    println!("Caracteres : {}", report.chars);
    println!("Top palavras:");
    for (word, count) in report.top_words {
        println!("  {word:<14} {count}");
    }
}
