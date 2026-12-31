fn width(s: &str) -> usize {
    s.find(':').unwrap_or(s.len())
}

fn main() {
    println!("{}", width("café:9"));
}
