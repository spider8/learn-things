// Follows bad advice: 'static everywhere. It compiles, but the tests with String do not.
fn longest(a: &'static str, b: &'static str) -> &'static str {
    if a.chars().count() >= b.chars().count() { a } else { b }
}

fn main() {}
