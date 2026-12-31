fn evens() -> impl Iterator<Item = u32> {
    (0..).step_by(2)
}

fn main() {
    for n in evens().take(5) {
        print!("{n} ");
    }
    println!();
}
