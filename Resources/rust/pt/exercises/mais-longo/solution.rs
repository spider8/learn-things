fn mais_longa<'a>(a: &'a str, b: &'a str) -> &'a str {
    if a.chars().count() >= b.chars().count() { a } else { b }
}

fn main() {
    println!("{}", mais_longa("maçã", "kiwi"));
}
