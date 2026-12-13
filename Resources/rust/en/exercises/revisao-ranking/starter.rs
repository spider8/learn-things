fn leader<'a>(v: &[(&'a str, u32)], min: u32) -> Option<&'a str> {
    None
}

fn main() {
    println!("{:?}", leader(&[("Ana", 8), ("Max", 9)], 5));
}
