// Stopping at 8 before the sum never goes past 10 nor overflows.
fn bonus(n: Option<u8>) -> Option<u8> {
    match n {
        Some(n) => Some(n.min(8) + 2),
        None => None,
    }
}

fn main() {
    println!("{:?}", bonus(Some(9)));
}
