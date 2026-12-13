// Implemente as duas funções devolvendo trechos do próprio texto, sem criar String.

fn primeira_palavra(texto: &str) -> &str {
    texto
}

fn ultima_palavra(texto: &str) -> &str {
    texto
}

fn main() {
    let frase = String::from("emprestar é barato");
    println!("[{}] [{}]", primeira_palavra(&frase), ultima_palavra(&frase));
}
