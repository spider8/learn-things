// A pattern without match: the None case leaves on the side.
fn bonus(n: Option<u8>) -> Option<u8> {
    let Some(x) = n else { return None };
    Some(x.saturating_add(2).min(10))
}

fn main() {}
