fn evens(a: i16, b: i16) -> usize {
    let mut n = 0;
    for i in a..=b {
        if i % 2 == 0 { n += 1; }
    }
    n
}

fn main() {
    println!("{}", evens(-2, 2));
}
