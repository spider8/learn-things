fn width(s: &str) -> usize {
    let copy = Box::<str>::from(s);
    copy.find(':').unwrap_or(copy.len())
}

fn main() {}
