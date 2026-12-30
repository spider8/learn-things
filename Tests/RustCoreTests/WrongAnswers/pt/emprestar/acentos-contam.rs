fn vogais(texto: &String) -> usize {
    let mut total = 0;
    for letra in texto.chars() {
        if "aeiouAEIOUáéíóúâêôãõïÁÉÍÓÚ".contains(letra) {
            total += 1;
        }
    }
    total
}

fn completar(texto: &mut String) {
    if !texto.ends_with('.') {
        texto.push('.');
    }
}

fn main() {
    let mut frase = String::from("Rust empresta");
    println!("{} vogais", vogais(&frase));
    completar(&mut frase);
    println!("{frase}");
}
