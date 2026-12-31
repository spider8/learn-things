fn check_capacity(f: fn(usize, usize) -> bool) {
    assert!(f(0, 1));
    assert!(f(9, 10));
    assert!(!f(10, 10));
    assert!(!f(11, 10));
    assert!(!f(0, 0));
}

fn main() {
    check_capacity(|used, cap| used < cap);
    println!("ok");
}
