fn largura(s: &str) -> usize {
    let copia = Box::<str>::from(s);
    copia.find(':').unwrap_or(copia.len())
}

fn main() {}
