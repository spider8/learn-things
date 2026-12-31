fn check_clamp(f: fn(i32, i32, i32) -> i32) {
    let _ = f;
}

fn main() {
    check_clamp(|x, lo, hi| x.clamp(lo, hi));
    println!("ok");
}
