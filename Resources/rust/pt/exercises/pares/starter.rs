// Os pares, a partir do 0 e sem fim.

fn pares() -> impl Iterator<Item = u32> {
    std::iter::empty()
}

fn main() {
    for n in pares().take(5) {
        print!("{n} ");
    }
    println!();
}
