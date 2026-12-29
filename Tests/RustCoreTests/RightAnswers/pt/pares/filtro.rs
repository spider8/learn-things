fn pares() -> impl Iterator<Item = u32> {
    (0..).filter(|n| n % 2 == 0)
}

fn main() {}
