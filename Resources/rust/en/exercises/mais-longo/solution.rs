fn longest<'a>(a: &'a str, b: &'a str) -> &'a str {
    if a.chars().count() >= b.chars().count() { a } else { b }
}

fn main() {
    println!("{}", longest("café", "kiwi"));
}
