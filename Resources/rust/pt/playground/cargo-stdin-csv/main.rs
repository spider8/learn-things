mod parser;

use std::collections::BTreeMap;
use std::io::{self, BufRead};

fn main() {
    let mut totais: BTreeMap<String, i64> = BTreeMap::new();
    for (i, linha) in io::stdin().lock().lines().map_while(Result::ok).enumerate() {
        if linha.trim().is_empty() { continue; }
        match parser::ler_linha(&linha) {
            Ok((nome, valor)) => *totais.entry(nome.to_string()).or_insert(0) += i64::from(valor),
            Err(msg) => eprintln!("linha {} ignorada: {msg}", i + 1),
        }
    }
    for (nome, total) in totais {
        println!("{nome}: {total}");
    }
}
