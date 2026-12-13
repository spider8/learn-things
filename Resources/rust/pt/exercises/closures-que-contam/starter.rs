// Faça compilar: a closure altera o total.

fn contar_vogais(texto: &str) -> usize {
    let mut total = 0;
    let contar = |c: char| {
        if c.to_lowercase().any(|v| "aeiouáéíóúàèìòùâêîôûãõäëïöü".contains(v)) {
            total += 1;
        }
    };
    for c in texto.chars() {
        contar(c);
    }
    total
}

fn main() {
    println!("{}", contar_vogais("Programação em Rust"));
}
