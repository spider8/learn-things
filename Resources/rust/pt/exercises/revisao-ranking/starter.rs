fn lider<'a>(v: &[(&'a str, u32)], min: u32) -> Option<&'a str> {
    None
}

fn main() {
    println!("{:?}", lider(&[("Ana", 8), ("Max", 9)], 5));
}
