// Alinhou para o lado errado.
fn ficha(nome: &str, idade: u32, altura: f64) -> String {
    format!("{nome}, {idade} anos, {altura:.2} m")
}
fn coluna(texto: &str) -> String {
    format!("[{texto:<8}]")
}
