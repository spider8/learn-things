fn limpar(v: &mut Vec<String>) {
    v.retain(|s| !s.trim().is_empty());
}

fn main() {
    let mut v = vec!["".into(), "Ana".into()];
    limpar(&mut v);
    println!("{v:?}");
}
