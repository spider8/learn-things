// Counts letters: é is two bytes, and the cut would land in the wrong place.
fn width(s: &str) -> usize {
    s.chars().take_while(|c| *c != ':').count()
}

fn main() {}
