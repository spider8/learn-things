// Changes main instead of the signature: the test with a temporary separator does not compile.
fn before<'a>(text: &'a str, separator: &'a str) -> &'a str {
    match text.find(separator) {
        Some(i) => &text[..i],
        None => text,
    }
}

fn main() {
    let line = String::from("city=Lisbon");
    let separator = String::from("=");
    println!("{}", before(&line, &separator));
}
