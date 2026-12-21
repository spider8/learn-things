// Adds in u16 and only then widens: two maximums overflow.
fn distance(a: u16, b: u16) -> u32 {
    u32::from(a + b)
}

fn main() {}
