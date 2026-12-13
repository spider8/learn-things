// Inverte os bytes e remonta: quebra as letras acentuadas.
fn inverter(texto: &str) -> String {
    let mut bytes = texto.as_bytes().to_vec();
    bytes.reverse();
    String::from_utf8_lossy(&bytes).to_string()
}

fn eh_palindromo(frase: &str) -> bool {
    let letras = frase.replace(' ', "").to_lowercase();
    letras == inverter(&letras)
}

fn main() {}
