// 255 + 2 não cabe em u8: estoura antes do min.
fn bonus(n: Option<u8>) -> Option<u8> {
    match n {
        Some(x) => Some((x + 2).min(10)),
        None => None,
    }
}

fn main() {}
