// Fix the parameter types and write the function bodies.
// Neither function should take ownership of the text.

fn vowels(text: String) -> usize {
    0
}

fn add_period(text: String) {
}

fn main() {
    let mut sentence = String::from("Rust borrows");
    println!("{} vowels", vowels(&sentence));
    add_period(&mut sentence);
    println!("{sentence}");
}
