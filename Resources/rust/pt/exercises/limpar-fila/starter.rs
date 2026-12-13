fn limpar(v: &mut Vec<String>) {
    let mut saida = Vec::new();
    for s in v.iter() {
        if !s.trim().is_empty() { saida.push(s.clone()); }
    }
    *v = saida;
}

fn main() {
    let mut v = vec!["".into(), "Ana".into()];
    limpar(&mut v);
    println!("{v:?}");
}
