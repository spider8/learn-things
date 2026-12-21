// Multiplies in u32 and only then converts: 100_000 * 100_000 has already overflowed.
fn area(x: u32, y: u32) -> u64 {
    (x * y) as u64
}

fn main() {}
