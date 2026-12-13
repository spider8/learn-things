// Compara bytes em vez de letras: no empate de "lua" com "céu", o acento desempata.
fn mais_longa<'a>(a: &'a str, b: &'a str) -> &'a str {
    if a.len() > b.len() { a } else { b }
}

fn main() {}
