fn first_non_empty<'a>(items: &'a [String]) -> Option<&'a str> {
    if items.len() == 0 {
        return None;
    }
    for s in items {
        let copia = s.clone();
        if copia.trim().len() != 0 {
            return Some(s.trim());
        }
    }
    None
}

fn main() {
    let v = vec!["  ".into(), " Rust ".into()];
    println!("{:?}", first_non_empty(&v));
}
