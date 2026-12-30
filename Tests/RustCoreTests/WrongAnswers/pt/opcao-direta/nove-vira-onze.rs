// Só 10 já está no limite, e 9 + 2 passa dele.
fn bonus(n: Option<u8>) -> Option<u8> {
    match n {
        Some(n) if n >= 10 => Some(10),
        Some(n) => Some(n + 2),
        None => None,
    }
}

fn main() {
    println!("{:?}", bonus(Some(9)));
}
