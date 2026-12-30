// O limite só olha a nota de antes da soma: 9 vira 11.
fn bonus(n: Option<u8>) -> Option<u8> {
    match n {
        Some(n) if n > 10 => Some(10),
        Some(n) => Some(n.saturating_add(2)),
        None => None,
    }
}

fn main() {
    println!("{:?}", bonus(Some(9)));
}
