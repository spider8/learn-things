fn inverter(texto: &str) -> String {
    let mut invertido = String::new();
    for c in texto.chars().rev() {
        invertido.push(c);
    }
    invertido
}

fn eh_palindromo(frase: &str) -> bool {
    let mut letras = String::new();
    for c in frase.chars() {
        if c != ' ' {
            letras.push_str(&c.to_lowercase().to_string());
        }
    }
    letras == inverter(&letras)
}

fn main() {
    println!("{}", inverter("ação"));
    println!("{}", eh_palindromo("A sacada da casa"));
}
