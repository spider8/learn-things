fn profile(name: &str, age: u32, height: f64) -> String {
    format!("{name}, {age} anos, {height:.2} m")
}

fn column(text: &str) -> String {
    format!("[{}{text}]", " ".repeat(8 - text.len()))
}

fn main() {
    println!("{}", profile("Ana", 31, 1.68));
    println!("{}", column("Rust"));
}
