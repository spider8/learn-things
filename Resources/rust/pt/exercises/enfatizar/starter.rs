// Faça compilar: a posse do texto precisa voltar de cada chamada.

fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

fn emphasize_twice(text: String) -> String {
    emphasize(text);
    emphasize(text)
}

fn main() {
    println!("{}", emphasize_twice(String::from("uau")));
}
