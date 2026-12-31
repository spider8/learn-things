// Alinhou para o lado errado.
fn profile(name: &str, age: u32, height: f64) -> String {
    format!("{name}, {age} anos, {height:.2} m")
}
fn column(text: &str) -> String {
    format!("[{text:<8}]")
}
