// Forgot the precision: 1.3 comes out as "1.3", not "1.30".
fn profile(name: &str, age: u32, height: f64) -> String {
    format!("{name}, {age} years old, {height} m")
}
fn column(text: &str) -> String {
    format!("[{text:>8}]")
}
