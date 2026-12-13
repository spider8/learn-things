fn clean(v: &mut Vec<String>) {
    let mut out = Vec::new();
    for s in v.iter() {
        if !s.trim().is_empty() { out.push(s.clone()); }
    }
    *v = out;
}

fn main() {
    let mut v = vec!["".into(), "Ana".into()];
    clean(&mut v);
    println!("{v:?}");
}
