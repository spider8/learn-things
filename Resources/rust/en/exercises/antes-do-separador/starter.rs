// Make it compile without changing main: the signature ties the separator to the
// result for no reason.

fn before<'a>(text: &'a str, separator: &'a str) -> &'a str {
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
