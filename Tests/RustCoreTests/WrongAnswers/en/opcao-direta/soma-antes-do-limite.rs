// 255 + 2 doesn't fit in a u8: it overflows before the min.
fn bonus(n: Option<u8>) -> Option<u8> {
    match n {
        Some(x) => Some((x + 2).min(10)),
        None => None,
    }
}

fn main() {}
