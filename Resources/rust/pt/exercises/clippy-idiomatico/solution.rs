fn primeiro_nao_vazio(itens: &[String]) -> Option<&str> {
    itens.iter().map(|s| s.trim()).find(|s| !s.is_empty())
}

fn main() {
    let v = vec!["  ".into(), " Rust ".into()];
    println!("{:?}", primeiro_nao_vazio(&v));
}
