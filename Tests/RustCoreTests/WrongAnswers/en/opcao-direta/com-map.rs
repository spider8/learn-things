// Correct, and short, but without the match this exercise practices.
fn bonus(n: Option<u8>) -> Option<u8> {
    n.map(|x| x.saturating_add(2).min(10))
}

fn main() {}
