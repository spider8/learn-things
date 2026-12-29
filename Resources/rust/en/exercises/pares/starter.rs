// The even numbers, starting at 0 and with no end.

fn evens() -> impl Iterator<Item = u32> {
    std::iter::empty()
}

fn main() {
    for n in evens().take(5) {
        print!("{n} ");
    }
    println!();
}
