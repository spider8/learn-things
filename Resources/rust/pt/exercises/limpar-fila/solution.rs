fn clean(v: &mut Vec<String>) {
    v.retain(|s| !s.trim().is_empty());
}

fn main() {
    let mut v = vec!["".into(), "Ana".into()];
    clean(&mut v);
    println!("{v:?}");
}
