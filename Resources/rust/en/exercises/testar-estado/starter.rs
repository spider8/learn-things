fn check_pop(f: fn(&mut Vec<i32>) -> Option<i32>) {
    let _ = f;
}

fn main() {
    check_pop(|v| v.pop());
    println!("ok");
}
