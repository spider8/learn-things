// Esqueceu a precisão: 1.3 sai "1.3", não "1.30".
fn profile(name: &str, age: u32, height: f64) -> String {
    format!("{name}, {age} anos, {height} m")
}
fn column(text: &str) -> String {
    format!("[{text:>8}]")
}
