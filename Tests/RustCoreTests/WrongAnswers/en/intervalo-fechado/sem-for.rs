fn evens(a: i16, b: i16) -> usize {
    (a..=b).filter(|i| i % 2 == 0).count()
}

fn main() {
    println!("{}", evens(-2, 2));
}
