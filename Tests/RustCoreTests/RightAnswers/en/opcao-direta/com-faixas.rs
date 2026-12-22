// Each range of grades has its own arm.
fn bonus(n: Option<u8>) -> Option<u8> {
    match n {
        None => None,
        Some(x @ 0..=8) => Some(x + 2),
        Some(_) => Some(10),
    }
}

fn main() {}
