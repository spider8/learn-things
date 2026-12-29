fn pares() -> impl Iterator<Item = u32> {
    (0..100).filter(|n| n % 2 == 0)
}

fn main() {
    for n in pares().take(5) {
        print!("{n} ");
    }
    println!();
}
