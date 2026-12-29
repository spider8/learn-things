// The name is looked at twice. Make it compile without copying the text.

fn badge(name: Option<String>) -> String {
    let greeting = if let Some(n) = name {
        format!("hello, {n}")
    } else {
        String::from("hello")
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
