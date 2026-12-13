fn accepts(n: u32) -> bool {
    n <= 10
}

fn main() {
    assert!(accepts(9));
    assert!(!accepts(11));
    println!("{}", accepts(10));
}
