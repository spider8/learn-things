fn primeiro_nao_vazio<'a>(itens: &'a [String]) -> Option<&'a str> {
    if itens.len() == 0 {
        return None;
    }
    for s in itens {
        let copia = s.clone();
        if copia.trim().len() != 0 {
            return Some(s.trim());
        }
    }
    None
}

fn main() {
    let v = vec!["  ".into(), " Rust ".into()];
    println!("{:?}", primeiro_nao_vazio(&v));
}
