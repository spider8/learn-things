// Conserte os tipos dos parâmetros e escreva o corpo das funções.
// Nenhuma delas deve tomar a posse do texto.

fn vowels(text: String) -> usize {
    0
}

fn add_period(text: String) {
}

fn main() {
    let mut sentence = String::from("Rust empresta");
    println!("{} vogais", vowels(&sentence));
    add_period(&mut sentence);
    println!("{sentence}");
}
