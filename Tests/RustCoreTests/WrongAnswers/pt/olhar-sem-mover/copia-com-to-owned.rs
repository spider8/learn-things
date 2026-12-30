fn cartao(nome: Option<String>) -> String {
    let saudacao = if let Some(n) = nome.to_owned() {
        format!("olá, {n}")
    } else {
        String::from("olá")
    };
    let tamanho = match &nome {
        Some(n) => n.chars().count(),
        None => 0,
    };
    format!("{saudacao} ({tamanho})")
}

fn main() {
    println!("{}", cartao(Some(String::from("Ana"))));
}
