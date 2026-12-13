fn medir(texto: String) -> (String, usize) {
    let tamanho = texto.len();
    (texto, tamanho)
}

fn mais_longo(a: String, b: String) -> String {
    if b.len() > a.len() { b } else { a }
}

fn main() {
    let (nome, tamanho) = medir(String::from("ferrugem"));
    println!("{nome} tem {tamanho} bytes");
    println!("{}", mais_longo(String::from("sol"), String::from("chuva")));
}
