// O nome é olhado duas vezes. Faça compilar sem copiar o texto.

fn cartao(nome: Option<String>) -> String {
    let saudacao = if let Some(n) = nome {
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
