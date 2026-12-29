fn cartao(nome: Option<String>) -> String {
    let texto = nome.as_deref().unwrap_or("");
    let saudacao = if texto.is_empty() { String::from("olá") } else { format!("olá, {texto}") };
    format!("{saudacao} ({})", texto.chars().count())
}

fn main() {}
