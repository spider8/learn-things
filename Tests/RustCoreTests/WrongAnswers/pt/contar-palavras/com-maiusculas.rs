use std::collections::HashMap;

fn contar(texto: &str) -> HashMap<String, u32> {
    let mut contagem = HashMap::new();
    for palavra in texto.split_whitespace() {
        *contagem.entry(palavra.to_string()).or_insert(0) += 1;
    }
    contagem
}

fn vezes(contagem: &HashMap<String, u32>, palavra: &str) -> u32 {
    contagem.get(palavra).copied().unwrap_or(0)
}

fn main() {}
