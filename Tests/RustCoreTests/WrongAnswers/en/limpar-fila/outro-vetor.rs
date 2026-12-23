fn clean(v: &mut Vec<String>) {
    let mut out = Vec::new();
    out.extend(v.drain(..).filter(|s| !s.trim().is_empty()));
    *v = out;
}

fn main() {}
