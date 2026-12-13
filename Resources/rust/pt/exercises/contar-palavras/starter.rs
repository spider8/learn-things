use std::collections::HashMap;

// Conte as palavras sem diferenciar maiúsculas de minúsculas.

fn contar(texto: &str) -> HashMap<String, u32> {
    HashMap::new()
}

fn vezes(contagem: &HashMap<String, u32>, palavra: &str) -> u32 {
    0
}

fn main() {
    let contagem = contar("O rato roeu a roupa do rei de Roma o rato");
    println!("rato: {}, o: {}, gato: {}", vezes(&contagem, "rato"), vezes(&contagem, "o"), vezes(&contagem, "gato"));
}
