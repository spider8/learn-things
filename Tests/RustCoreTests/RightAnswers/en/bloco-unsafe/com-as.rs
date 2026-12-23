fn read_ref(value: &i32) -> i32 {
    let p = value as *const i32;
    let n = unsafe { *p };
    n
}

fn main() {
    let n = 42;
    println!("{}", read_ref(&n));
}
