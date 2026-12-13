fn vogais(texto: &String) -> usize {
    texto.chars().filter(|c| "aeiou".contains(*c)).count()
}

fn completar(texto: &mut String) {
    texto.push('.');
}

fn main() {}
