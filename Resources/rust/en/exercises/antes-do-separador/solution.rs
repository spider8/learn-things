fn before<'a>(text: &'a str, separator: &str) -> &'a str {
    match text.find(separator) {
        Some(i) => &text[..i],
        None => text,
    }
}

fn main() {
    let line = String::from("city=Lisbon");
    let key;
    {
        let separator = String::from("=");
        key = before(&line, &separator);
    }
    println!("{key}");
}
