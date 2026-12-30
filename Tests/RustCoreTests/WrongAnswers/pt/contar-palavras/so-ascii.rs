use std::collections::HashMap;

fn contar(texto: &str) -> HashMap<String, u32> {
    let mut contagem = HashMap::new();
    for palavra in texto.split_whitespace() {
        *contagem.entry(palavra.to_ascii_lowercase()).or_insert(0) += 1;
    }
    contagem
}

fn vezes(contagem: &HashMap<String, u32>, palavra: &str) -> u32 {
    contagem.get(&palavra.to_lowercase()).copied().unwrap_or(0)
}

fn main() {
    let contagem = contar("O rato roeu a roupa do rei de Roma o rato");
    println!("rato: {}, o: {}, gato: {}", vezes(&contagem, "rato"), vezes(&contagem, "o"), vezes(&contagem, "gato"));
}
