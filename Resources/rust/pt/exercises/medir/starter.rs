// Implemente as duas funções. Elas recebem a posse dos textos.

fn medir(texto: String) -> (String, usize) {
    (texto, 0)
}

fn mais_longo(a: String, b: String) -> String {
    a
}

fn main() {
    let (nome, tamanho) = medir(String::from("ferrugem"));
    println!("{nome} tem {tamanho} bytes");
    println!("{}", mais_longo(String::from("sol"), String::from("chuva")));
}
