fn check_capacity(f: fn(usize, usize) -> bool) {
    assert!(f(9, 10));
    assert!(!f(11, 10));
}

fn main() {
    check_capacity(|used, cap| used < cap);
    println!("ok");
}
