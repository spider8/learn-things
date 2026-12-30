fn bonus(n: Option<u8>) -> Option<u8> {
    match n {
        Some(x) if x >= 8 => Some(10),
        Some(x) => Some(x + 2),
        None => None,
    }
}

fn main() {
    println!("{:?}", bonus(Some(9)));
}
