fn leader<'a>(v: &[(&'a str, u32)], min: u32) -> Option<&'a str> {
    let mut best = 0;
    let mut name = None;
    for &(n, score) in v {
        if score >= min && score > best {
            best = score;
            name = Some(n);
        }
    }
    name
}

fn main() {
    println!("{:?}", leader(&[("Ana", 8), ("Max", 9)], 5));
}
