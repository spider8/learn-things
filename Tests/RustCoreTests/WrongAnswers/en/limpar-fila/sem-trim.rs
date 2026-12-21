// Only removes empty text: a string of spaces stays.
fn clean(v: &mut Vec<String>) {
    v.retain(|s| !s.is_empty());
}

fn main() {}
