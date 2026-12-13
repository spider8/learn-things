fn largura(s: &str) -> usize {
    s.find(':').unwrap_or(s.len())
}

fn main() {
    println!("{}", largura("café:9"));
}
