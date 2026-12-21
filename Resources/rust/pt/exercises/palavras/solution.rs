fn primeira_palavra(texto: &str) -> &str {
    for (i, byte) in texto.bytes().enumerate() {
        if byte == b' ' {
            return &texto[..i];
        }
    }
    texto
}

fn ultima_palavra(texto: &str) -> &str {
    let mut inicio = 0;
    for (i, byte) in texto.bytes().enumerate() {
        if byte == b' ' {
            inicio = i + 1;
        }
    }
    &texto[inicio..]
}

fn main() {
    let frase = String::from("emprestar é barato");
    println!("[{}] [{}]", primeira_palavra(&frase), ultima_palavra(&frase));
}
