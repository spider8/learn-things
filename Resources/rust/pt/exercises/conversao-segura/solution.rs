fn distance(a: u16, b: u16) -> u32 {
    u32::from(a) + u32::from(b)
}

fn main() {
    println!("{}", distance(40000, 40000));
}
