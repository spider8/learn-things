// Faça compilar: a assinatura precisa dizer de onde vem a referência devolvida.

fn mais_longa<'a>(a: &str, b: &str) -> &str {
    if a.chars().count() >= b.chars().count() { a } else { b }
}

fn main() {
    println!("{}", mais_longa("maçã", "kiwi"));
}
