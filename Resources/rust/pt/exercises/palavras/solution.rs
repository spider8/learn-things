fn primeira_palavra(texto: &str) -> &str {
    for (i, letra) in texto.bytes().enumerate() {
        if letra == b' ' {
            return &texto[..i];
        }
    }
    texto
}

fn ultima_palavra(texto: &str) -> &str {
    let mut inicio = 0;
    for (i, letra) in texto.bytes().enumerate() {
        if letra == b' ' {
            inicio = i + 1;
        }
    }
    &texto[inicio..]
}

fn main() {
    let frase = String::from("emprestar é barato");
    println!("[{}] [{}]", primeira_palavra(&frase), ultima_palavra(&frase));
}
