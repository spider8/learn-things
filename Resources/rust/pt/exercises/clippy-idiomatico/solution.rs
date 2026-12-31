fn first_non_empty(items: &[String]) -> Option<&str> {
    items.iter().map(|s| s.trim()).find(|s| !s.is_empty())
}

fn main() {
    let v = vec!["  ".into(), " Rust ".into()];
    println!("{:?}", first_non_empty(&v));
}
