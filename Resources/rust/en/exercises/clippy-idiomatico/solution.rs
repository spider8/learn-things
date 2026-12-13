fn first_non_empty<'a>(items: &'a [String]) -> Option<&'a str> {
    items.iter().map(|s| s.trim()).find(|s| !s.is_empty())
}

fn main() {
    let v = vec!["  ".into(), " Rust ".into()];
    println!("{:?}", first_non_empty(&v));
}
