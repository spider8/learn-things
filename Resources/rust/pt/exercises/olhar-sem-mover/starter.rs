// O nome é olhado duas vezes. Faça compilar sem copiar o texto.

fn badge(name: Option<String>) -> String {
    let greeting = if let Some(n) = name {
        format!("olá, {n}")
    } else {
        String::from("olá")
    };
    let size = match name {
        Some(n) => n.chars().count(),
        None => 0,
    };
    format!("{greeting} ({size})")
}

fn main() {
    println!("{}", badge(Some(String::from("Ana"))));
}
