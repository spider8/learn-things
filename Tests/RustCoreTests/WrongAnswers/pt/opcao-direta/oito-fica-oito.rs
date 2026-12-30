// De 8 em diante a nota fica como está.
fn bonus(n: Option<u8>) -> Option<u8> {
    match n {
        Some(n @ 0..=7) => Some(n + 2),
        Some(n) => Some(n.min(10)),
        None => None,
    }
}

fn main() {
    println!("{:?}", bonus(Some(9)));
}
