fn read_ref(value: &i32) -> i32 {
    unsafe { *(value as *const i32) }
}

fn main() {
    let n = 42;
    println!("{}", read_ref(&n));
}
