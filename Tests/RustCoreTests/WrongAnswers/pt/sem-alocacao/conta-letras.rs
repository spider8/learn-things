// Conta letras: o é vale dois bytes, e o corte sairia no lugar errado.
fn largura(s: &str) -> usize {
    s.chars().take_while(|c| *c != ':').count()
}

fn main() {}
