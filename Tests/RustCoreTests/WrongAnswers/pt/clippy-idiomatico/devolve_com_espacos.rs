// Usa o trim só para testar e devolve o texto com os espaços.
fn primeiro_nao_vazio(itens: &[String]) -> Option<&str> {
    itens.iter().map(String::as_str).find(|s| !s.trim().is_empty())
}

fn main() {}
