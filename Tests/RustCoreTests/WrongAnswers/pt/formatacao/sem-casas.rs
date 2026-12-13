// Esqueceu a precisão: 1.3 sai "1.3", não "1.30".
fn ficha(nome: &str, idade: u32, altura: f64) -> String {
    format!("{nome}, {idade} anos, {altura} m")
}
fn coluna(texto: &str) -> String {
    format!("[{texto:>8}]")
}
