fn inverter(texto: &str) -> String {
    let mut invertido = String::new();
    for c in texto.chars().rev() {
        invertido.push(c);
    }
    invertido
}

fn eh_palindromo(frase: &str) -> bool {
    let letras: Vec<u8> = frase.to_lowercase().bytes().filter(|b| *b != b' ').collect();
    letras.iter().eq(letras.iter().rev())
}

fn main() {
    println!("{}", inverter("ação"));
    println!("{}", eh_palindromo("A sacada da casa"));
}
