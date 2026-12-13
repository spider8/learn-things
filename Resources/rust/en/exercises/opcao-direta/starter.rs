fn bonus(n: Option<u8>) -> Option<u8> {
    if n.is_some() {
        Some(n.unwrap().saturating_add(2).min(10))
    } else {
        None
    }
}

fn main() {
    println!("{:?}", bonus(Some(9)));
}
