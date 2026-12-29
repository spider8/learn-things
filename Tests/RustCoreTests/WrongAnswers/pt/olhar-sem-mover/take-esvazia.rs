fn cartao(mut nome: Option<String>) -> String {
    let saudacao = if let Some(n) = nome.take() {
        format!("olá, {n}")
    } else {
        String::from("olá")
    };
    let tamanho = match nome {
        Some(n) => n.chars().count(),
        None => 0,
    };
    format!("{saudacao} ({tamanho})")
}

fn main() {
    println!("{}", cartao(Some(String::from("Ana"))));
}
