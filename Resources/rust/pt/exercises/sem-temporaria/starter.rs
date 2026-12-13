fn area(x: u32, y: u32) -> u64 {
    let mut a = x as u64;
    a *= y as u64;
    return a;
}

fn main() {
    println!("{}", area(4, 7));
}
