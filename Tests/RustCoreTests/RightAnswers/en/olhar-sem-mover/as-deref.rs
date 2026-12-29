fn badge(name: Option<String>) -> String {
    let text = name.as_deref().unwrap_or("");
    let greeting = if text.is_empty() { String::from("hello") } else { format!("hello, {text}") };
    format!("{greeting} ({})", text.chars().count())
}

fn main() {}
