fn size(s: &String) -> usize {
    s.len()
}

fn main() {
    let a = String::from("rustacean");
    let n = size(&a); // borrows: a is still valid
    let b = a;        // moves: a is no longer valid
    println!("{b} has {n} bytes");
    // println!("{a}"); // uncomment this line and read error E0382
}
