// Segue um conselho errado: 'static em tudo. Compila, mas os testes com String não.
fn mais_longa(a: &'static str, b: &'static str) -> &'static str {
    if a.chars().count() >= b.chars().count() { a } else { b }
}

fn main() {}
