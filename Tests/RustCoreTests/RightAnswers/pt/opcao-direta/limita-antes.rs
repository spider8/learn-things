// Quem para em 8 antes da soma não passa de 10 nem estoura.
fn bonus(n: Option<u8>) -> Option<u8> {
    match n {
        Some(n) => Some(n.min(8) + 2),
        None => None,
    }
}

fn main() {
    println!("{:?}", bonus(Some(9)));
}
