fn read_ref(value: &i32) -> i32 {
    let p: *const i32 = value;
    unsafe { p.read() }
}

fn main() {
    let n = 42;
    println!("{}", read_ref(&n));
}
