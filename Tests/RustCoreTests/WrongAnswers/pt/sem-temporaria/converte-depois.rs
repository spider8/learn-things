// Multiplica em u32 e só depois converte: 100_000 * 100_000 já estourou.
fn area(x: u32, y: u32) -> u64 {
    (x * y) as u64
}

fn main() {}
