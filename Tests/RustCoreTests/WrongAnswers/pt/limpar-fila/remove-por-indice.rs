fn limpar(v: &mut Vec<String>) {
    let mut i = 0;
    while i < v.len() {
        if v[i].trim().is_empty() { v.remove(i); } else { i += 1; }
    }
}

fn main() {
    let mut v = vec!["".into(), "Ana".into()];
    limpar(&mut v);
    println!("{v:?}");
}
