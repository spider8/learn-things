fn width(s: &str) -> usize {
    let copy = s.to_string();
    copy.find(':').unwrap_or(copy.len())
}

fn main() {
    println!("{}", width("café:9"));
}
