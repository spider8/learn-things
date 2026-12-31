fn evens() -> impl Iterator<Item = u32> {
    (1..).map(|n| n * 2)
}

fn main() {
    for n in evens().take(5) {
        print!("{n} ");
    }
    println!();
}
