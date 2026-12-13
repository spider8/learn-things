// Make it compile: the signature has to say where the returned reference comes from.

fn longest<'a>(a: &str, b: &str) -> &str {
    if a.chars().count() >= b.chars().count() { a } else { b }
}

fn main() {
    println!("{}", longest("café", "kiwi"));
}
