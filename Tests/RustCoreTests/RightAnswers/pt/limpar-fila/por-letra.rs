fn clean(v: &mut Vec<String>) {
    v.retain(|s| s.chars().any(|c| !c.is_whitespace()));
}

fn main() {
    let mut v = vec!["".into(), "Ana".into()];
    clean(&mut v);
    println!("{v:?}");
}
