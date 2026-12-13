fn leader<'a>(v: &[(&'a str, u32)], min: u32) -> Option<&'a str> {
    v.iter().filter(|p| p.1 >= min).max_by_key(|p| p.1).map(|p| p.0)
}

fn main() {
    println!("{:?}", leader(&[("Ana", 8), ("Max", 9)], 5));
}
