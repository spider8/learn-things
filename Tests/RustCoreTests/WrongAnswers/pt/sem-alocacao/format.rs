fn width(s: &str) -> usize {
    let copy = format!("{s}");
    copy.find(':').unwrap_or(copy.len())
}

fn main() {}
