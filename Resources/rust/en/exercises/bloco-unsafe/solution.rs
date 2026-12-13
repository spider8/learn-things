fn read_ref(value: &i32) -> i32 {
    let p: *const i32 = value;
    // SAFETY: `p` comes from a valid, aligned `&i32` that lives for the entire read.
    unsafe { *p }
}

fn main() {
    let n = 42;
    println!("{}", read_ref(&n));
}
