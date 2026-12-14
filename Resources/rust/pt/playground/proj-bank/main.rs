use std::io::{self, BufRead};
use playground::{Banco, formatar_reais};

fn main() {
    let mut banco = Banco::new();
    for linha in io::stdin().lock().lines().map_while(Result::ok) {
        let partes: Vec<&str> = linha.split_whitespace().collect();
        match partes.as_slice() {
            ["abrir", nome] => println!("abrir {nome}: {}", banco.abrir(nome)),
            ["depositar", nome, v] => {
                let c: i64 = v.parse().unwrap_or(0);
                println!("depositar {nome}: {:?}", banco.depositar(nome, c));
            }
            ["transferir", de, para, v] => {
                let c: i64 = v.parse().unwrap_or(0);
                println!("transferir {de}->{para}: {:?}", banco.transferir(de, para, c));
            }
            _ => {}
        }
    }
    println!("--- Saldos ---");
    for (nome, centavos) in banco.saldos() {
        println!("{nome:<10} {}", formatar_reais(centavos));
    }
    println!("--- Extrato ({} ops) ---", banco.historico().len());
    for item in banco.historico() {
        println!("  {item}");
    }
}
