// Conserte os tipos dos parâmetros e escreva o corpo das funções.
// Nenhuma delas deve tomar a posse do texto.

fn vogais(texto: String) -> usize {
    0
}

fn completar(texto: String) {
}

fn main() {
    let mut frase = String::from("Rust empresta");
    println!("{} vogais", vogais(&frase));
    completar(&mut frase);
    println!("{frase}");
}
