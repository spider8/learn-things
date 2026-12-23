fn read_ref(value: &i32) -> i32 {
    let _p: *const i32 = value;
    unsafe {}
    *value
}

fn main() {
    let n = 42;
    println!("{}", read_ref(&n));
}
