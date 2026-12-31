// Usa o trim só para testar e devolve o texto com os espaços.
fn first_non_empty(items: &[String]) -> Option<&str> {
    items.iter().map(String::as_str).find(|s| !s.trim().is_empty())
}

fn main() {}
