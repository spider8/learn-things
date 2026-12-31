// Faça compilar sem mudar o main: a assinatura liga o separador ao resultado
// sem necessidade.

fn before<'a>(text: &'a str, separator: &'a str) -> &'a str {
    match text.find(separator) {
        Some(i) => &text[..i],
        None => text,
    }
}

fn main() {
    let line = String::from("city=Recife");
    let key;
    {
        let separator = String::from("=");
        key = before(&line, &separator);
    }
    println!("{key}");
}
