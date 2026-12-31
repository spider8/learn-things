fn check_capacity(f: fn(usize, usize) -> bool) {
    let _ = f;
}

fn main() {
    check_capacity(|used, cap| used < cap);
    println!("ok");
}
