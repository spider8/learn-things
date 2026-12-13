fn leader<'a>(v: &[(&'a str, u32)], min: u32) -> Option<&'a str> {
    v.iter().copied()
        .filter(|p| p.1 >= min)
        .reduce(|a, b| if b.1 > a.1 { b } else { a })
        .map(|p| p.0)
}

fn main() {
    println!("{:?}", leader(&[("Ana", 8), ("Max", 9)], 5));
}
