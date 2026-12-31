fn distance(a: u16, b: u16) -> u32 {
    a as u32 + b as u32
}

fn main() {
    println!("{}", distance(40000, 40000));
}
