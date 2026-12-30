fn badge(name: Option<String>) -> String {
    let greeting = if let Some(n) = name.to_owned() {
        format!("hello, {n}")
    } else {
        String::from("hello")
    };
    let size = match &name {
        Some(n) => n.chars().count(),
        None => 0,
    };
    format!("{greeting} ({size})")
}

fn main() {
    println!("{}", badge(Some(String::from("Ana"))));
}
