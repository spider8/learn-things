// Os pares, a partir do 0 e sem fim.

fn evens() -> impl Iterator<Item = u32> {
    std::iter::empty()
}

fn main() {
    for n in evens().take(5) {
        print!("{n} ");
    }
    println!();
}
