fn largura(s: &str) -> usize {
    let copia = s.to_string();
    copia.find(':').unwrap_or(copia.len())
}

fn main() {
    println!("{}", largura("café:9"));
}
