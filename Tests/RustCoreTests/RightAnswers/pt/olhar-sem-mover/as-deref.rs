fn badge(name: Option<String>) -> String {
    let text = name.as_deref().unwrap_or("");
    let greeting = if text.is_empty() {
        String::from("olá")
    } else {
        format!("olá, {text}")
    };
    format!("{greeting} ({})", text.chars().count())
}

fn main() {}
