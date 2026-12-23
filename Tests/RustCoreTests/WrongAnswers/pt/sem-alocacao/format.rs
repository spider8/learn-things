fn largura(s: &str) -> usize {
    let copia = format!("{s}");
    copia.find(':').unwrap_or(copia.len())
}

fn main() {}
