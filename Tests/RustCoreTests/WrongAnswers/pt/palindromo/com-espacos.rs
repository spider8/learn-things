fn inverter(texto: &str) -> String {
    let mut invertido = String::new();
    for c in texto.chars().rev() {
        invertido.push(c);
    }
    invertido
}

fn eh_palindromo(frase: &str) -> bool {
    let letras = frase.to_lowercase();
    letras == inverter(&letras)
}

fn main() {}
