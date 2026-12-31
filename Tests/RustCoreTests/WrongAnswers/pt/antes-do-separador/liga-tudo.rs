// Muda o main em vez da assinatura: o teste com separador temporário não compila.
fn before<'a>(text: &'a str, separator: &'a str) -> &'a str {
    match text.find(separator) {
        Some(i) => &text[..i],
        None => text,
    }
}

fn main() {
    let line = String::from("city=Recife");
    let separator = String::from("=");
    println!("{}", before(&line, &separator));
}
