fn ficha(nome: &str, idade: u32, altura: f64) -> String {
    format!("{nome}, {idade} anos, {altura:.2} m")
}

fn coluna(texto: &str) -> String {
    format!("[{}{texto}]", " ".repeat(8 - texto.len()))
}

fn main() {
    println!("{}", ficha("Ana", 31, 1.68));
    println!("{}", coluna("Rust"));
}
