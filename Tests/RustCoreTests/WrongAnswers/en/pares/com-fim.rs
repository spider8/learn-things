fn evens() -> impl Iterator<Item = u32> {
    (0..100).filter(|n| n % 2 == 0)
}

fn main() {
    for n in evens().take(5) {
        print!("{n} ");
    }
    println!();
}
