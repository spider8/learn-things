fn bonus(n: Option<u8>) -> Option<u8> {
    match n {
        Some(x) => Some(x.saturating_add(2).min(10)),
        None => None,
    }
}

fn main() {
    println!("{:?}", bonus(Some(9)));
}
