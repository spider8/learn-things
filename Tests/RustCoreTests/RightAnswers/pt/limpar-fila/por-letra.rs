fn limpar(v: &mut Vec<String>) {
    v.retain(|s| s.chars().any(|c| !c.is_whitespace()));
}

fn main() {
    let mut v = vec!["".into(), "Ana".into()];
    limpar(&mut v);
    println!("{v:?}");
}
