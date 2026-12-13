// Compares bytes instead of letters: in the tie between "moon" and "café", the accent decides.
fn longest<'a>(a: &'a str, b: &'a str) -> &'a str {
    if a.len() > b.len() { a } else { b }
}

fn main() {}
